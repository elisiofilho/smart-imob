class Lead < ApplicationRecord
  STAGES = {
    "received" => "Aguardando contato",
    "conversation" => "Em conversa",
    "documentation_sent" => "Documentação enviada",
    "visit_scheduled" => "Visita agendada",
    "visit_completed" => "Visita realizada",
    "proposal_sent" => "Proposta enviada",
    "negotiation" => "Em negociação",
    "won" => "Venda fechada",
    "lost" => "Perdido"
  }.freeze

  ACTIONS = {
    "first_contact" => "Fazer primeiro contato",
    "follow_up" => "Retomar contato",
    "send_materials" => "Enviar informações do empreendimento",
    "schedule_visit" => "Agendar visita",
    "confirm_visit" => "Confirmar visita",
    "request_documents" => "Solicitar documentação",
    "send_proposal" => "Enviar proposta",
    "follow_up_proposal" => "Acompanhar proposta"
  }.freeze

  belongs_to :assignee, class_name: "User", optional: true
  belongs_to :development, optional: true
  has_many :lead_events
  has_many :service_sessions

  validates :name, :phone, :received_at, presence: true
  validates :stage, inclusion: { in: STAGES.keys }
  validates :next_action, inclusion: { in: ACTIONS.keys }, allow_nil: true
  validates :next_action_on, presence: true, if: :next_action
  validates :next_action, presence: true, if: :next_action_on
  validate :received_at_not_in_future
  validate :broker_as_assignee

  scope :visible_to, ->(user) { user.manager? ? all : where(assignee: user) }
  scope :open_opportunities, -> { where.not(stage: %w[ won lost ]) }

  scope :follow_ups_due, -> { open_opportunities.where(next_action_on: ..Date.current) }
  scope :assigned_opportunities, -> { open_opportunities.where.not(assignee_id: nil) }
  scope :awaiting_contact, -> { where.not(id: LeadEvent.where(kind: "first_contact").select(:lead_id)) }
  scope :awaiting_contact_from_prior_days, -> {
    open_opportunities.awaiting_contact.where(received_at: ...Time.current.beginning_of_day)
  }

  def register!(actor)
    transaction do
      self.assignee = actor if actor.broker?
      save!
      record_event!("registered", actor, occurred_at: received_at)
    end
  end

  def assign!(actor, broker)
    raise ActiveRecord::RecordNotFound unless actor.manager?

    with_lock do
      return if assignee_id == broker&.id

      service_sessions.open.first&.finish!(outcome: ServiceSession::REASSIGNED)
      update!(assignee: broker)
      record_event!("assigned", actor)
    end
  end

  def link_development!(actor, item)
    move_as(actor) do
      return if development_id == item&.id

      previous = development&.name
      update!(development: item)
      record_event!("development_linked", actor, details: { previous: previous, development: item&.name })
    end
  end

  def record_first_contact!(actor, occurred_at)
    move_as(actor) do
      return if lead_events.exists?(kind: "first_contact")

      validate_event_time!(occurred_at)
      record_event!("first_contact", actor, occurred_at: occurred_at)
    end
  end

  def change_stage!(actor, new_stage, occurred_at)
    move_as(actor) do
      return if stage == new_stage

      validate_event_time!(occurred_at)
      last_change = lead_events.where(kind: "stage_changed").maximum(:occurred_at)
      if last_change && occurred_at < last_change
        invalid_movement!("Informe um horário igual ou posterior à última mudança de etapa.")
      end

      previous = stage
      update!(stage: new_stage)
      record_event!("stage_changed", actor, occurred_at: occurred_at, details: { from: previous, to: stage })
    end
  end

  def schedule_follow_up!(actor, action, date)
    move_as(actor) do
      update!(next_action: action, next_action_on: date)
      record_event!("follow_up_scheduled", actor, details: follow_up_details)
    end
  end

  def complete_follow_up!(actor, event_id)
    move_as(actor) do
      return unless next_action

      latest = lead_events.where(kind: "follow_up_scheduled").maximum(:id)
      invalid_movement!("A próxima ação mudou. Confira a ficha antes de concluir.") unless latest.to_s == event_id

      details = follow_up_details
      update!(next_action: nil, next_action_on: nil)
      record_event!("follow_up_completed", actor, details: details)
    end
  end

  private

  def move_as(actor)
    with_lock do
      raise ActiveRecord::RecordNotFound unless actor.manager? || actor.id == assignee_id

      yield
    end
  end

  def record_event!(kind, actor, occurred_at: Time.current, details: {})
    lead_events.create!(kind: kind, actor: actor, assignee: assignee, occurred_at: occurred_at, details: details)
  end

  def follow_up_details
    { action: next_action, due_on: next_action_on.iso8601 }
  end

  def validate_event_time!(time)
    return if time && time.between?(received_at, Time.current)

    invalid_movement!("Informe um horário entre a entrada do lead e agora.")
  end

  def invalid_movement!(message)
    errors.add(:base, message)
    raise ActiveRecord::RecordInvalid, self
  end

  def received_at_not_in_future
    errors.add(:received_at, "deve ser até o momento atual") if received_at && received_at > Time.current
  end

  def broker_as_assignee
    errors.add(:assignee, "deve ser um corretor") if assignee && !assignee.broker?
  end
end
