require "uri"

class Development < ApplicationRecord
  normalizes :materials_url, with: ->(value) { value.strip.presence }

  validates :name, presence: true
  validate :materials_url_is_web_url

  scope :search, ->(query) {
    pattern = "%#{sanitize_sql_like(query)}%"
    where('name COLLATE "und-x-icu" ILIKE :pattern OR location COLLATE "und-x-icu" ILIKE :pattern', pattern: pattern)
  }

  def materials_web_uri
    return if materials_url.blank?

    uri = URI.parse(materials_url)
    uri if uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    nil
  end

  private

  def materials_url_is_web_url
    errors.add(:materials_url, :invalid_web_url) if materials_url.present? && materials_web_uri.nil?
  end
end
