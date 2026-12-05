require "uri"

class Development < ApplicationRecord
  normalizes :materials_url, with: ->(value) { value.strip.presence }

  validates :name, presence: true
  validate :materials_url_is_web_url

  scope :search, ->(query) {
    pattern = "%#{sanitize_sql_like(query)}%"
    where('name COLLATE "und-x-icu" ILIKE :pattern OR location COLLATE "und-x-icu" ILIKE :pattern', pattern: pattern)
  }

  private

  def materials_url_is_web_url
    return if materials_url.blank?

    url = URI.parse(materials_url)
    return if url.is_a?(URI::HTTP) && url.host.present?

    errors.add(:materials_url, :invalid_web_url)
  rescue URI::InvalidURIError
    errors.add(:materials_url, :invalid_web_url)
  end
end
