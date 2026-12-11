class Shift < ApplicationRecord
  MODES = {
    "on_site" => "Na imobiliária",
    "external" => "Externo (Plantão de vendas)",
    "remote" => "Remoto"
  }.freeze

  belongs_to :broker, class_name: "User"
  has_many :service_sessions

  scope :open, -> { where(ended_at: nil) }

  validates :mode, inclusion: { in: MODES.keys }
  validates :started_at, presence: true

  def finish!
    with_lock do
      return if ended_at?

      if service_sessions.open.exists?
        errors.add(:base, "Encerre o atendimento em aberto antes de encerrar o plantão.")
        raise ActiveRecord::RecordInvalid, self
      end

      update!(ended_at: Time.current)
    end
  end
end
