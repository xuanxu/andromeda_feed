# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require_relative '../lib/andromeda_feed'

class PoetryTest < Minitest::Test
  def search(body, status: 200)
    client = Faraday.new do |f|
      f.adapter :test do |stub|
        stub.get('https://poetrydb.org/title,lines/Andromeda:word/title,author') do
          [status, {}, JSON.generate(body)]
        end
      end
    end
    PoetryDB.andromeda(client)
  end

  def test_matches_in_title_or_lines_are_unique_by_title_and_author
    first = { title: 'Night', author: 'A' }
    poems = search([first, { title: 'Night', author: 'B' }, first])

    assert_equal ['A', 'B'], poems.map(&:author)
    refute_equal poems.first.url, poems.last.url
  end

  def test_exact_plain_text_link
    poem = PoetryDB::Poem.new('Night: #1', 'A & B')
    assert_equal 'https://poetrydb.org/author,title/A%20%26%20B:abs;Night%3A%20%231:abs/title,author,lines.text', poem.url
  end

  def test_no_matches
    assert_empty search({ status: 404, reason: 'Not found' })
    assert_empty search([])
  end

  def test_failures_are_not_reported_as_no_matches
    assert_raises(RuntimeError) { search([], status: 503) }
    assert_raises(RuntimeError) { search({ status: 500 }) }
  end

  def test_invalid_entries_fail_before_sharing_any_results
    assert_raises(RuntimeError) { search([{ title: 'Night', author: 'A' }, { title: 'Dawn', author: nil }]) }
    assert_raises(RuntimeError) { search([{ title: ' ', author: 'B' }]) }
  end
end

class SharePoemsTest < Minitest::Test
  def setup
    @feed = AndromedaFeed.new
    @poem = PoetryDB::Poem.new('Night', 'A')
    @dir = Dir.mktmpdir
    @history = File.join(@dir, 'posted')
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def share(target, poems = [@poem])
    capture_io { @feed.post_poems(poems, target, history: @history) }
  end

  def test_each_destination_gets_a_link_once
    posts = []
    @feed.define_singleton_method(:mastodon_post) do |text, _|
      posts << text
      Faraday::Response.new(status: 200)
    end
    @feed.define_singleton_method(:bluesky_post) do |text, url, _|
      posts << [text, url]
      Faraday::Response.new(status: 200)
    end
    client = Object.new
    client.define_singleton_method(:post) { |path, body| posts << [path, JSON.parse(body)] }
    @feed.define_singleton_method(:x_client) { client }

    2.times { %w[mastodon bluesky x].each { |target| share(target) } }

    text = "📖 Night by A\n#{@poem.url}"
    assert_equal [text, ['📖 Night by A', @poem.url], ['tweets', { 'text' => text }]], posts
  end

  def test_retry_skips_the_successful_part_of_a_failed_batch
    poems = [@poem, PoetryDB::Poem.new('Dawn', 'B')]
    attempts = []
    @feed.define_singleton_method(:mastodon_post) do |text, _|
      attempts << text
      Faraday::Response.new(status: attempts.size == 2 ? 503 : 200)
    end

    assert_raises(RuntimeError) { share('mastodon', poems) }
    share('mastodon', poems)
    assert_equal 3, attempts.size
    assert_equal attempts[1], attempts[2]
    refute_equal attempts[0], attempts[1]
  end

  def test_failed_bluesky_login_leaves_no_receipt
    @feed.define_singleton_method(:bluesky_post) { |*| nil }
    assert_raises(RuntimeError) { share('bluesky') }
    assert_empty File.read(@history)
  end

  def test_unknown_destination
    assert_raises(ArgumentError) { share('other') }
    refute_path_exists @history
  end
end
