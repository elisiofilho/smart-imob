class Lead < ApplicationRecord
  STAGES = {
    "attempted_contact" => "Tentativa de contato",
    "conversation" => "Em conversa",
    "documentation_received" => "Documentação recebida",
    "documentation_sent" => "Documentação enviada",
    "documentation_pending" => "Documentação com pendência",
    "client_approved" => "Cliente aprovado",
    "client_conditioned" => "Cliente condicionado",
    "bacen_scr" => "Bacen/SCR",
    "spc_serasa" => "SPC/SERASA",
    "visit_scheduled" => "Visita agendada",
    "visit_completed" => "Visita realizada",
    "proposal_sent" => "Proposta enviada",
    "proposal_signed" => "Proposta assinada",
    "compliance_sent" => "Conformidade enviada",
    "compliance_signed" => "Conformidade assinada",
    "awaiting_bank_signature" => "Aguardando assinatura banco",
    "won" => "Venda realizada",
    "no_progress" => "Sem evolução"
  }.freeze

  NO_PROGRESS_REASONS = {
    "unanswered_calls" => "Cliente não atendeu as ligações (convencional/whatsapp)",
    "unanswered_messages" => "Cliente não respondeu as mensagens",
    "stopped_responding" => "Cliente parou de responder",
    "chose_another_agency" => "Cliente optou por outra imobiliária",
    "unfavorable_conditions" => "Condições comerciais não favoráveis"
  }.freeze
  INTEREST_TYPES = %w[ Casa Apartamento Lote ].freeze
  ORIGINS = [ "Indicação", "Instagram", "Instagram - Campanha", "Facebook - Campanha", "Facebook", "Site",
              "Portal imobiliário", "WhatsApp", "Plantão", "Outro" ].freeze
  OTHER_ORIGIN = "Outro"

  STAGE_ALIASES = {
    "received" => "attempted_contact",
    "negotiation" => "proposal_sent",
    "lost" => "no_progress"
  }.freeze
  LEGACY_STAGES = {
    "received" => "Aguardando contato",
    "negotiation" => "Em negociação",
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
  belongs_to :team, optional: true
  belongs_to :development, optional: true
  has_many :lead_events
  has_many :service_sessions

  validates :name, :phone, :received_at, presence: true
  validates :stage, inclusion: { in: STAGES.keys }
  validates :interest_type, inclusion: { in: INTEREST_TYPES }, allow_blank: true
  validates :next_action, inclusion: { in: ACTIONS.keys }, allow_nil: true
  validates :next_action_on, presence: true, if: :next_action
  validates :next_action, presence: true, if: :next_action_on
  validate :received_at_not_in_future
  validate :broker_as_assignee

  scope :visible_to, ->(user) {
    if user.admin? || user.supervisor?
      all
    elsif user.manager?
      where(team_id: user.managed_team&.id || -1)
    else
      where(assignee: user)
    end
  }
  scope :open_opportunities, -> { where.not(stage: %w[ won no_progress ]) }

  scope :follow_ups_due, -> { open_opportunities.where(next_action_on: ..Date.current) }
  scope :assigned_opportunities, -> { open_opportunities.where.not(assignee_id: nil) }
  scope :awaiting_contact, -> { where.not(id: LeadEvent.where(kind: "first_contact").select(:lead_id)) }
  scope :awaiting_contact_from_prior_days, -> {
    open_opportunities.awaiting_contact.where(received_at: ...Time.current.beginning_of_day)
  }

  def register!(actor)
    transaction do
      self.assignee = actor if actor.broker? || actor.sdr?
      self.team ||= assignee&.team
      save!
      record_event!("registered", actor, occurred_at: received_at)
    end
  end

  def assign!(actor, broker)
    raise ActiveRecord::RecordNotFound unless actor.admin? || actor.supervisor? || (actor.manager? && actor.managed_team&.id == team_id)
    raise ActiveRecord::RecordNotFound if broker && (!(broker.broker? || broker.sdr?) || !broker.active?)
    raise ActiveRecord::RecordNotFound if actor.manager? && broker && broker.team_id != actor.managed_team&.id

    with_lock do
      return if assignee_id == broker&.id

      service_sessions.open.first&.finish!(outcome: ServiceSession::REASSIGNED)
      update!(assignee: broker, team: broker&.team || team)
      record_event!("assigned", actor)
    end
  end

  def handoff_to_broker!(actor, broker)
    with_lock do
      raise ActiveRecord::RecordNotFound unless actor.sdr? && actor.id == assignee_id && broker&.broker? && broker.active? && broker.team_id == team_id

      service_sessions.open.first&.finish!(outcome: ServiceSession::REASSIGNED)
      update!(assignee: broker)
      record_event!("sdr_handoff", actor, details: { broker: broker.name })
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

  def change_stage!(actor, new_stage, occurred_at, no_progress_reason: nil)
    move_as(actor) do
      return if stage == new_stage && new_stage != "no_progress"
      invalid_movement!("O SDR deve transferir o lead ao corretor antes de registrar uma venda realizada.") if actor.sdr? && new_stage == "won"
      if new_stage == "no_progress" && !NO_PROGRESS_REASONS.key?(no_progress_reason)
        invalid_movement!("Informe o motivo da não evolução.")
      end
      if stage == new_stage
        latest_reason = lead_events.where(kind: "stage_changed").order(id: :desc).first&.details&.[]("no_progress_reason")
        return if latest_reason == NO_PROGRESS_REASONS.fetch(no_progress_reason)
      end

      validate_event_time!(occurred_at)
      last_change = lead_events.where(kind: "stage_changed").maximum(:occurred_at)
      if last_change && occurred_at < last_change
        invalid_movement!("Informe um horário igual ou posterior à última mudança de etapa.")
      end

      previous = stage
      update!(stage: new_stage)
      details = { from: previous, to: stage }
      details[:no_progress_reason] = NO_PROGRESS_REASONS.fetch(no_progress_reason) if new_stage == "no_progress"
      record_event!("stage_changed", actor, occurred_at: occurred_at, details: details)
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
      raise ActiveRecord::RecordNotFound unless actor.admin? || actor.supervisor? || actor.id == assignee_id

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
    errors.add(:assignee, "deve ser corretor ou SDR") if assignee && !(assignee.broker? || assignee.sdr?)
    errors.add(:team, "deve corresponder ao time do responsável") if assignee && team_id != assignee.team_id
  end
end
