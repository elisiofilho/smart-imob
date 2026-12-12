class LeadsController < ApplicationController
  before_action :require_manager, only: :assign
  before_action :require_broker, only: :handoff
  before_action :require_lead_operator, only: %i[ new create ]
  before_action :load_lead, except: %i[ index new create ]
  before_action :load_brokers, only: %i[ new create show ]
  before_action :load_developments, only: %i[ new create show ]
  rescue_from ActiveRecord::RecordInvalid, with: :invalid_movement
  rescue_from ArgumentError, with: :invalid_movement

  def index
    @queue = params[:queue]
    @leads = Lead.visible_to(current_user).includes(:assignee).order(received_at: :desc, id: :desc)
    if lead_user_filter_available?
      @lead_users = User.where(role: %i[ broker sdr ]).order(:name)
      @lead_users = @lead_users.where(team: current_user.managed_team) if current_user.manager?
      @assignee_id = params[:assignee_id].presence
      if @assignee_id && (selected_user = @lead_users.find_by(id: @assignee_id))
        @leads = @leads.where(assignee: selected_user)
      else
        @assignee_id = nil
      end
    end
    @stage = params[:stage]
    @leads = @leads.where(stage: @stage) if Lead::STAGES.key?(@stage)
    @registered_period = params[:registered_period]
    from = case @registered_period
    when "today" then Time.current.beginning_of_day
    when "week" then Time.current.beginning_of_week
    when "month" then Time.current.beginning_of_month
    end
    @leads = @leads.where(created_at: from..Time.current) if from
    @leads = case @queue
    when "today"
      @leads.open_opportunities.where(next_action_on: Date.current)
    when "overdue"
      @leads.open_opportunities.where(next_action_on: ...Date.current)
    when "follow_ups"
      @leads.follow_ups_due.reorder(:next_action_on, :id)
    when "assigned"
      @leads.assigned_opportunities
    when "assigned_pending"
      @leads.assigned_opportunities.awaiting_contact
    when "awaiting_contact"
      @leads.awaiting_contact_from_prior_days
    else
      @leads
    end
  end

  def show
    @service_sessions = @lead.service_sessions.includes(shift: :broker).order(started_at: :desc).to_a
    @open_service = @service_sessions.find { |service| !service.ended_at? }
    @open_shift = Shift.open.find_by(broker: current_user) if current_user.broker? || current_user.sdr?
    @events = @lead.lead_events.includes(:actor, :assignee).order(occurred_at: :desc, id: :desc).to_a
    @first_contact = @events.find { |event| event.kind == "first_contact" }
    @follow_up_event = @events.select { |event| event.kind == "follow_up_scheduled" }.max_by(&:id)
    @no_progress_reason = @events.find do |event|
      event.kind == "stage_changed" && event.details["to"] == "no_progress" && event.details["no_progress_reason"].present?
    end&.details&.fetch("no_progress_reason", nil)
  end

  def new
    @lead = Lead.new
  end

  def create
    details = params.expect(lead: [ :name, :phone, :origin, :origin_details, :development_name, :development_id, :interest_type, :received_at, :assignee_id ])
    @selected_origin = details[:origin].to_s
    @origin_details = details[:origin_details].to_s
    @lead = Lead.new(details.except(:received_at, :assignee_id, :development_id, :origin, :origin_details))
    unless @selected_origin.blank? || Lead::ORIGINS.include?(@selected_origin)
      @lead.errors.add(:origin, "selecione uma origem válida")
      return render :new, status: :unprocessable_entity
    end
    if @selected_origin == Lead::OTHER_ORIGIN && @origin_details.blank?
      @lead.errors.add(:origin, "descreva a origem selecionada como Outro")
      return render :new, status: :unprocessable_entity
    end
    @lead.origin = if @selected_origin == Lead::OTHER_ORIGIN
      @origin_details.strip
    else
      @selected_origin.presence
    end
    if current_user.admin? || current_user.supervisor?
      @lead.assignee = selected_broker(details[:assignee_id]) if details[:assignee_id].present?
      @lead.team = @lead.assignee&.team
    else
      @lead.team = current_user.team
    end
    @lead.development = find_development(details[:development_id])
    @lead.received_at = local_time(details[:received_at])
    @lead.register!(current_user)
    redirect_to @lead, notice: "Lead registrado.", status: :see_other
  rescue ArgumentError
    @lead.errors.add(:received_at, "é inválida")
    render :new, status: :unprocessable_entity
  rescue ActiveRecord::RecordInvalid => error
    flash.now.alert = error.record.errors.full_messages.to_sentence
    render :new, status: :unprocessable_entity
  end

  def assign
    selected = selected_broker(params[:assignee_id], team: current_user.manager? ? current_user.managed_team : nil)
    @lead.assign!(current_user, selected)
    redirect_to @lead, notice: "Responsável atualizado.", status: :see_other
  end

  def handoff
    @lead.handoff_to_broker!(current_user, selected_broker(params[:assignee_id], role: :broker, team: current_user.team))
    redirect_to @lead, notice: "Lead transferido para o corretor.", status: :see_other
  end

  def link_development
    selection = params.expect(lead: [ :development_id ])
    @lead.link_development!(current_user, find_development(selection[:development_id]))
    redirect_to @lead, notice: "Vínculo do empreendimento atualizado.", status: :see_other
  end

  def first_contact
    @lead.record_first_contact!(current_user, local_time(params[:occurred_at]))
    redirect_to @lead, notice: "Primeiro contato registrado.", status: :see_other
  end

  def change_stage
    @lead.change_stage!(current_user, params[:stage].to_s, local_time(params[:occurred_at]),
      no_progress_reason: params[:no_progress_reason].presence)
    redirect_to @lead, notice: "Etapa atualizada.", status: :see_other
  end

  def schedule_follow_up
    date = Date.iso8601(params[:next_action_on].to_s)
    @lead.schedule_follow_up!(current_user, params[:next_action].to_s, date)
    redirect_to @lead, notice: "Próxima ação agendada.", status: :see_other
  end

  def complete_follow_up
    @lead.complete_follow_up!(current_user, params[:event_id])
    redirect_to @lead, notice: "Retorno concluído.", status: :see_other
  end

  private

  def lead_user_filter_available?
    current_user.admin? || current_user.supervisor? || current_user.manager?
  end

  def load_lead
    @lead = Lead.visible_to(current_user).find(params[:id])
  end

  def load_developments
    @developments = Development.order(:name, :id)
  end

  def find_development(id)
    Development.find(id) if id.present?
  end

  def load_brokers
    if current_user.admin? || current_user.supervisor? || current_user.manager?
      @brokers = User.where(role: %i[ broker sdr ], active: true).order(:name)
      @teams = Team.order(:name) if current_user.admin? || current_user.supervisor?
      @brokers = @brokers.where(team: current_user.managed_team) if current_user.manager?
    end
  end

  def selected_broker(id, role: nil, team: nil)
    users = User.where(role: role || %i[ broker sdr ], active: true)
    users = users.where(team: team) if team
    users.find(id) if id.present?
  end

  def local_time(value)
    return Time.current if value.blank?
    raise ArgumentError unless value.is_a?(String) && value.match?(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}\z/)

    Date.iso8601(value.first(10))
    hour, minute = value.last(5).split(":").map(&:to_i)
    raise ArgumentError unless hour.between?(0, 23) && minute.between?(0, 59)

    Time.zone.strptime(value, "%Y-%m-%dT%H:%M")
  end

  def invalid_movement(error)
    message = error.is_a?(ArgumentError) ? "Informe uma data ou horário válido." : error.record.errors.full_messages.to_sentence
    redirect_to @lead, alert: message, status: :see_other
  end
end
