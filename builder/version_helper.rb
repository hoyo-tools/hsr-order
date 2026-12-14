# frozen_string_literal: true

require_relative 'fandom_api'
require 'date'
require 'nokogiri'

module VersionHelper
  def self.fetch_versions
    response = FandomApi.fetch(
      action: 'parse',
      pageid: 345,
      prop: 'text'
    )
    html = response['parse']['text']['*']
    doc = Nokogiri::HTML(html)

    tables = doc.css('table.article-table')

    versions = []

    tables.each do |table|
      table.css('tr').each do |row|
        first_cell = row.at_css('td')
        third_cell = row.css('td')[2]

        next unless first_cell && third_cell

        version_number = first_cell.text.strip
        release_date = third_cell.text.strip

        versions << {
          version: version_number,
          start_date: release_date
        }
      end
    end

    versions.each_with_index do |version, index|
      if index.zero?
        version[:end_date] = Date.today.to_s
      else
        next_version = versions[index - 1]
        version[:end_date] = (Date.parse(next_version[:start_date]) - 1).to_s
      end
    end

    versions
  end

  fetch_versions

  def self.check(date)
    target = Date.parse(date)
    versions = fetch_versions

    version = versions.find do |entry|
      target >= Date.parse(entry[:start_date]) &&
        target <= Date.parse(entry[:end_date])
    end

    return version[:version] if version

    return 'Pre' if target < Date.parse(versions.last[:start_date])

    nil
  end
end
