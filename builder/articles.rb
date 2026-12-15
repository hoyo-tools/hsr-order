# frozen_string_literal: true

require 'nokogiri'
require 'date'

require_relative 'fandom_api'
require_relative 'version_helper'
require 'pp'

class Articles
  def self.parse(page, id)
    response = FandomApi.fetch(
      action: 'parse',
      pageid: id,
      prop: 'text'
    )

    html = response['parse']['text']['*']
    doc = Nokogiri::HTML(html)

    articles = []
    titles = []
    hoyo_link = nil
    external_links = {}

    doc.css('table:not(.navbox)').each do |table|
      table.css('tr').each do |row|
        cells = row.css('td')

        next if cells.length < 2

        date = clean_date(cells[0].text.strip)

        link = cells[1].at_css("a[href^='/wiki/']")
        next unless link

        wiki_title =
          link['href']
          .sub('/wiki/', '')
          .then { |value| CGI.unescape(value) }
          .gsub('_', ' ')

        title = wiki_title.sub(%r{^HoYoLAB/Articles/}, '')

        titles << wiki_title

        articles << {
          title: title,
          wiki_title: wiki_title,
          date: date,
          series: page,
          hoyo_link: hoyo_link,
          type: 'Article',
          version: VersionHelper.check(date)
        }
      end
    end

    titles.each_slice(50) do |batch|
      params = {
        action: 'query',
        prop: 'extlinks',
        titles: batch.join('|'),
        ellimit: 'max',
        format: 'json'
      }

      response = FandomApi.fetch(params)

      response.dig('query', 'pages').each_value do |page|
        external_links[page['title']] = page['extlinks']
      end
    end

    articles.each do |article|
      links = external_links[article[:wiki_title]] || []

      article[:hoyo_link] = links.find do |link|
        link['*'].include?('hoyolab.com')
      end&.dig('*')
    end

    articles
  end

  def self.clean_date(raw)
    Date.parse(raw).to_s
  rescue ArgumentError
    nil
  end
end
