# frozen_string_literal: true

require 'faraday'
require 'json'
require 'uri'

module PoetryDB
  Poem = Data.define(:title, :author) do
    def url
      # Match both fields exactly so poems with the same title have distinct links.
      fields = [author, title].map { |field| "#{URI.encode_uri_component(field)}:abs" }
      "https://poetrydb.org/author,title/#{fields.join(';')}/title,author,lines.text"
    end

    def caption
      "📖 #{title} by #{author}"
    end
  end

  def self.andromeda(client = Faraday)
    # One term across two fields matches the title OR the lines.
    response = client.get('https://poetrydb.org/title,lines/Andromeda:word/title,author') do |request|
      request.options.timeout = 15
    end
    raise "PoetryDB returned HTTP #{response.status}" unless response.success?

    results = JSON.parse(response.body)
    # PoetryDB reports no matches as a JSON status inside a successful response.
    return [] if results.is_a?(Hash) && results['status'] == 404
    raise 'Unexpected PoetryDB response' unless results.is_a?(Array)

    results.map do |row|
      valid = row.is_a?(Hash) && %w[title author].all? do |field|
        row[field].is_a?(String) && !row[field].strip.empty?
      end
      raise 'Missing PoetryDB title or author' unless valid

      Poem.new(row['title'], row['author'])
    end.uniq
  end
end
