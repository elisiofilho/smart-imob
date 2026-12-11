class DashboardController < ApplicationController
  PERIODS = { "today" => "Hoje", "week" => "Esta semana", "month" => "Este mês" }.freeze
  MILESTONES = {
    "first_contact" => "Primeiros contatos",
    "visit_scheduled" => "Visitas agendadas",
    "visit_completed" => "Visitas realizadas",
    "proposal_sent" => "Propostas enviadas",
    "won" => "Vendas realizadas"
  }.freeze

  def show
    now = Time.current
    @period = PERIODS.key?(params[:period]) ? params[:period] : "today"
    from = case @period
    when "week" then now.beginning_of_week
    when "month" then now.beginning_of_month
    else now.beginning_of_day
    end
    period = from..now

    leads = Lead.visible_to(current_user)
    @registered_count = leads.where(created_at: period).count
    @counts = leads.group(:stage).count
    load_worklist(leads)

    brokers = User.where(role: %i[ broker sdr ]).order(:name)
    brokers = brokers.where(id: current_user.id) if current_user.broker? || current_user.sdr?
    brokers = brokers.where(team_id: current_user.managed_team&.id || -1) if current_user.manager?
    load_activity(brokers, period)
    load_presence(brokers, now) if current_user.admin? || current_user.supervisor? || current_user.manager?
  end

  private

  def load_worklist(leads)
    due = leads.follow_ups_due
    @due_today_count = due.where(next_action_on: Date.current).count
    @overdue_count = due.where(next_action_on: ...Date.current).count
    @due_actions = due.reorder(:next_action_on, :id).limit(12)
    @pending_count = leads.awaiting_contact_from_prior_days.count
    assigned = leads.assigned_opportunities
    @assigned_count = assigned.count
    @assigned_pending = assigned.awaiting_contact.count
    @assigned_leads = assigned.includes(:assignee).order(received_at: :desc, id: :desc).limit(12)
    @open_services = ServiceSession.open.where(lead_id: leads.select(:id)).count
  end

  def load_activity(brokers, period)
    services = ServiceSession.joins(:shift).where(shifts: { broker_id: brokers.select(:id) }).group("shifts.broker_id")
    @started = services.where(started_at: period).count
    finished = services.where(ended_at: period)
    @finished = finished.count
    @active_time = finished.sum(:active_milliseconds)
    @open = services.open.count

    stage = Arel.sql("lead_events.details->>'to'")
    events = LeadEvent.where(occurred_at: period)
    @milestones = events.where(assignee_id: brokers.select(:id), kind: "stage_changed")
      .where(stage.in(MILESTONES.keys - [ "first_contact" ])).group(:assignee_id, stage).distinct.count(:lead_id)
    contacts = events.where(assignee_id: brokers.select(:id), kind: "first_contact").group(:assignee_id)
    contacts.distinct.count(:lead_id).each do |id, count|
      @milestones[[ id, "first_contact" ]] = count
    end

    @wait_to_contact = contacts.joins(:lead)
      .average(Arel.sql("EXTRACT(EPOCH FROM (lead_events.occurred_at - leads.received_at))"))
    first_sessions = ServiceSession.select("MIN(service_sessions.id)").group(:lead_id)
    @wait_to_start = services.where(id: first_sessions, started_at: period).joins(:lead)
      .average(Arel.sql("EXTRACT(EPOCH FROM (service_sessions.started_at - leads.received_at))"))

    @activity_brokers = brokers.where(id: @started.keys | @finished.keys | @open.keys | @milestones.keys.map(&:first))
  end

  def load_presence(brokers, now)
    @roster = brokers.to_a
    enabled = @roster.select(&:active?)
    @enabled_count = enabled.size
    shifts = Shift.where(broker_id: enabled.map(&:id))
    @open_shifts = shifts.open.index_by(&:broker_id)
    @ended_today = shifts.where(ended_at: now.beginning_of_day..now)
      .order(ended_at: :asc, id: :asc).index_by(&:broker_id)
  end
end
