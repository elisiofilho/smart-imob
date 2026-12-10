require "uri"

class Development < ApplicationRecord
  PHOTO_TYPES = %w[ image/jpeg image/png image/webp image/gif ].freeze
  MAX_PHOTO_BYTES = 10.megabytes
  MAX_PHOTOS_PER_UPLOAD = 10

  has_many_attached :photos

  TYPES = %w[ Casa Apartamento Terreno ].freeze
  PRICE_RANGES = [
    "Até R$ 250 mil",
    "Mais de R$ 250 mil até R$ 500 mil",
    "Mais de R$ 500 mil até R$ 750 mil",
    "Mais de R$ 750 mil até R$ 1 milhão",
    "Mais de R$ 1 milhão até R$ 2 milhões",
    "Mais de R$ 2 milhões"
  ].freeze

  before_validation :normalize_delivery

  validates :name, presence: true
  validates :unit_types, inclusion: { in: TYPES }, allow_blank: true, if: :will_save_change_to_unit_types?
  validates :price_range, inclusion: { in: PRICE_RANGES }, allow_blank: true, if: :will_save_change_to_price_range?
  validate :materials_links_are_web_urls

  scope :search, ->(query) {
    pattern = "%#{sanitize_sql_like(query)}%"
    where('name COLLATE "und-x-icu" ILIKE :pattern OR location COLLATE "und-x-icu" ILIKE :pattern OR address COLLATE "und-x-icu" ILIKE :pattern', pattern: pattern)
  }

  def materials_links_text
    materials_links.join("\n")
  end

  def materials_links_text=(text)
    self.materials_links = text.to_s.lines.map(&:strip).reject(&:blank?).uniq
  end

  def location_web_uri
    web_uri(location.to_s.strip)
  end

  def materials_web_uris
    materials_links.filter_map { |link| web_uri(link) }
  end

  private

  def normalize_delivery
    self.delivery_on = nil if delivered?
    self.delivery_forecast = nil if will_save_change_to_delivery_on? || will_save_change_to_delivered?
  end

  def materials_links_are_web_urls
    return if materials_links.all? { |link| web_uri(link) }

    errors.add(:materials_links_text, :invalid_web_url)
  end

  def web_uri(link)
    uri = URI.parse(link)
    uri if uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    nil
  end
end
