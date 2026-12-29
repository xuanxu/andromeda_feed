# frozen_string_literal: true

require_relative 'util'
require_relative 'poetry_db'
require 'fileutils'

class AndromedaFeed
  include Util

  def update_papers
    yesterday_papers = astroph_andromeda_daily_query

    yesterday_papers.each do |paper|
      title = paper.title
      url = paper.url
      text = "#{emojis.sample} #{title}\n#{url}"

      begin
        tweet_body = { text: text }
        x_client.post("tweets", tweet_body.to_json)
        puts "  Paper twitted!"
      rescue Exception => e
        puts "  ‼️💥 ERROR posting paper to X: #{e.message}"
      end

      begin
        mastodon_post(text, nil)
        puts "  Paper posted to Mastodon!"
      rescue Exception => e
        puts "  ‼️💥 ERROR posting paper to Mastodon: #{e.message}"
      end

      begin
        text = "#{emojis.sample} #{title}"
        bluesky_post(text, url, nil)
        puts "  Paper posted to Bluesky!"
      rescue Exception => e
        puts "  ‼️💥 ERROR posting paper to Bluesky: #{e.message}"
      end
    end

    yesterday_papers.size
  end

  def update_apod
    pic = apod_today
    m31_in_apod = pic.title.to_s.include? "Andromeda"

    if m31_in_apod
      text = "#{pic.title} #{apod_url_today}"
      image_file_url = apod_image_url(pic)
      image_file = File.open(URI.open(image_file_url))

      begin
        mastodon_post(text, image_file)
        puts "  APOD posted to Mastodon!"
      rescue Exception => e
        puts "  ‼️💥 ERROR sending image to Mastodon: #{e.message}"
      end

      begin
        uploaded_media = x_media(image_file.path, image_file_url)
        tweet_body = {text: text, media: {media_ids: [uploaded_media["media_id_string"]]}}

        x_client.post("tweets", tweet_body.to_json)
        puts "  APOD twitted!"
      rescue Exception => e
        puts "  ‼️💥 ERROR sending image to X: #{e.message}"
      end
    end

    m31_in_apod
  end

  def post_poems(poems, target, history: 'tmp/posted_poems')
    raise ArgumentError, 'Choose mastodon, bluesky or x' unless %w[mastodon bluesky x].include?(target)

    # The same works can match on every run. Record each successful delivery
    # before trying the next one, including when two tasks run concurrently.
    FileUtils.mkdir_p(File.dirname(history))
    File.open(history, 'a+') do |file|
      raise 'Cannot lock poem history' unless file.flock(File::LOCK_EX)
      file.rewind
      posted = file.readlines(chomp: true)
      poems.each do |poem|
        key = "#{target} #{poem.url}"
        next if posted.include?(key)

        post_poem(poem, target)
        file.puts key
        file.flush
        posted << key
        puts "Posted #{poem.title} to #{target}"
      end
    end
  end

  def emojis
    %w(✨ 🛰 🌠 💫 🚀 🌌 💥 ⚡️ 📃 🔭 🌟)
  end

  private

  def post_poem(poem, target)
    text = "#{poem.caption}\n#{poem.url}"
    case target
    when 'mastodon'
      raise 'Mastodon post failed' unless mastodon_post(text, nil).success?
    when 'bluesky'
      raise 'Bluesky post failed' unless bluesky_post(poem.caption, poem.url, nil)&.success?
    when 'x'
      x_client.post('tweets', { text: text }.to_json)
    end
  end
end
