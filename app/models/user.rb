class User < ApplicationRecord
  has_secure_password
  has_one_attached :profile_photo
  has_many :broker_access_events, foreign_key: :broker_id, inverse_of: :broker
  belongs_to :team, optional: true
  has_one :managed_team, class_name: "Team", foreign_key: :manager_id, inverse_of: :manager

  PROFILE_PHOTO_TYPES = %w[ image/jpeg image/png image/webp image/gif ].freeze
  BRAZILIAN_STATES = {
    "AC" => "Acre", "AL" => "Alagoas", "AP" => "Amapá", "AM" => "Amazonas", "BA" => "Bahia",
    "CE" => "Ceará", "DF" => "Distrito Federal", "ES" => "Espírito Santo", "GO" => "Goiás",
    "MA" => "Maranhão", "MT" => "Mato Grosso", "MS" => "Mato Grosso do Sul", "MG" => "Minas Gerais",
    "PA" => "Pará", "PB" => "Paraíba", "PR" => "Paraná", "PE" => "Pernambuco", "PI" => "Piauí",
    "RJ" => "Rio de Janeiro", "RN" => "Rio Grande do Norte", "RS" => "Rio Grande do Sul", "RO" => "Rondônia",
    "RR" => "Roraima", "SC" => "Santa Catarina", "SP" => "São Paulo", "SE" => "Sergipe", "TO" => "Tocantins"
  }.freeze

  ROLES = {
    "admin" => "Administrador", "supervisor" => "Supervisor", "manager" => "Gerente",
    "broker" => "Corretor", "sdr" => "SDR"
  }.freeze

  enum :role, ROLES.keys.index_with(&:itself), validate: true
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 12 }, allow_nil: true
  validates :creci_state, inclusion: { in: BRAZILIAN_STATES.keys }, allow_blank: true
  validate :team_membership_matches_role
  validate :creci_number_and_state_are_paired
  validate :profile_photo_must_be_an_image

  private

  def team_membership_matches_role
    errors.add(:team, "é obrigatório para gerentes, corretores e SDRs") if (manager? || broker? || sdr?) && team_id.blank?
    errors.add(:team, "só pode ser associado a gerentes, corretores e SDRs") if (admin? || supervisor?) && team_id.present?
  end

  def creci_number_and_state_are_paired
    return if creci_number.blank? == creci_state.blank?

    errors.add(:creci_number, "e estado devem ser informados juntos")
  end

  def profile_photo_must_be_an_image
    return unless profile_photo.attached?

    unless PROFILE_PHOTO_TYPES.include?(profile_photo.blob.content_type)
      errors.add(:profile_photo, "deve ser uma imagem JPG, PNG, WebP ou GIF")
    end

    errors.add(:profile_photo, "deve ter no máximo 5 MB") if profile_photo.blob.byte_size > 5.megabytes
  end
end
