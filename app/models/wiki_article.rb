class WikiArticle < ApplicationRecord
  validates :title, :body, presence: true

  scope :search, ->(query) {
    pattern = "%#{sanitize_sql_like(query)}%"
    where('title COLLATE "und-x-icu" ILIKE :pattern OR category COLLATE "und-x-icu" ILIKE :pattern OR body COLLATE "und-x-icu" ILIKE :pattern', pattern: pattern)
  }
end
