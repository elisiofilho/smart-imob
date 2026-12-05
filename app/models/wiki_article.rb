class WikiArticle < ApplicationRecord
  has_rich_text :content
  before_validation :sync_searchable_body

  validates :title, :body, presence: true
  validate :content_uses_wiki_uploads

  scope :search, ->(query) {
    pattern = "%#{sanitize_sql_like(query)}%"
    where('title COLLATE "und-x-icu" ILIKE :pattern OR category COLLATE "und-x-icu" ILIKE :pattern OR body COLLATE "und-x-icu" ILIKE :pattern', pattern: pattern)
  }

  private

  def sync_searchable_body
    self.body = content.to_plain_text if rich_text_content
  end

  def content_uses_wiki_uploads
    return unless rich_text_content&.body

    invalid = content.body.attachables.any? do |attachable|
      !attachable.is_a?(ActiveStorage::Blob) || !attachable.metadata["wiki_upload"]
    end
    errors.add(:body, "contém anexos inválidos. Use o botão de anexar do editor") if invalid
  end
end
