class User < ApplicationRecord
  has_secure_password
  has_one_attached :profile_photo
  has_many :broker_access_events, foreign_key: :broker_id, inverse_of: :broker

  PROFILE_PHOTO_TYPES = %w[ image/jpeg image/png image/webp image/gif ].freeze

  enum :role, { manager: "manager", broker: "broker" }, validate: true
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 12 }, allow_nil: true
  validate :profile_photo_must_be_an_image

  private

  def profile_photo_must_be_an_image
    return unless profile_photo.attached?

    unless PROFILE_PHOTO_TYPES.include?(profile_photo.blob.content_type)
      errors.add(:profile_photo, "deve ser uma imagem JPG, PNG, WebP ou GIF")
    end

    errors.add(:profile_photo, "deve ter no máximo 5 MB") if profile_photo.blob.byte_size > 5.megabytes
  end
end
