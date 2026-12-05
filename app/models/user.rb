class User < ApplicationRecord
  has_secure_password

  enum :role, { manager: "manager", broker: "broker" }, validate: true
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 12 }, allow_nil: true
end
