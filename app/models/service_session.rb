class ServiceSession < ApplicationRecord
  OUTCOMES = {
    "follow_up" => "Retorno pendente",
    "visit_scheduled" => "Visita agendada",
    "no_contact" => "Sem resposta do cliente",
    "completed" => "Atendimento concluído"
  }.freeze
  REASSIGNED = "reassigned"

  belongs_to :lead
  belongs_to :shift
  has_one :broker, through: :shift

  scope :open, -> { where(ended_at: nil) }

  validates :started_at, presence: true
  validates :outcome, inclusion: { in: OUTCOMES.keys + [ REASSIGNED ] }, if: :ended_at?

  def self.start!(lead:, broker:)
    lead.with_lock do
      raise ActiveRecord::RecordNotFound unless lead.assignee_id == broker.id

      shift = Shift.open.find_by(broker: broker)
      unless shift
        lead.errors.add(:base, "Inicie um plantão para atender.")
        raise ActiveRecord::RecordInvalid, lead
      end

      shift.with_lock do
        if shift.ended_at?
          lead.errors.add(:base, "Inicie um plantão para atender.")
          raise ActiveRecord::RecordInvalid, lead
        end

        now = Time.current
        shift.service_sessions.create!(lead: lead, started_at: now, active_since: now)
      end
    end
  end

  def pause!
    update!(active_milliseconds: elapsed_milliseconds, active_since: nil) if active_since?
  end

  def resume!
    update!(active_since: Time.current) unless active_since?
  end

  def finish!(outcome:)
    now = Time.current
    update!(active_milliseconds: elapsed_milliseconds(now), active_since: nil, ended_at: now, outcome: outcome)
  end

  def elapsed_milliseconds(now = Time.current)
    return active_milliseconds unless active_since

    active_milliseconds + ([ now - active_since, 0 ].max * 1000).round
  end

  def outcome_label
    outcome == REASSIGNED ? "Lead reatribuído" : OUTCOMES.fetch(outcome)
  end
end
