class DashboardController < ApplicationController
  PERIODS = { "today" => "Hoje", "week" => "Esta semana", "month" => "Este mês" }.freeze
  MILESTONES = {
    "first_contact" => "Primeiros contatos",
    "visit_scheduled" => "Visitas agendadas",
    "visit_completed" => "Visitas realizadas",
    "proposal_sent" => "Propostas enviadas",
    "won" => "Vendas fechadas"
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
    @due_today_count = leads.follow_ups_due.where(next_action_on: Date.current).count
    @overdue_count = leads.follow_ups_due.where(next_action_on: ...Date.current).count
    @pending_count = leads.awaiting_contact_from_prior_days.count

    brokers = User.broker.order(:name)
    brokers = brokers.where(id: current_user.id) if current_user.broker?
    load_activity(brokers, period)
    load_presence(brokers.where(active: true), now) if current_user.manager?
  end

  private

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
    events.where(assignee_id: brokers.select(:id), kind: "first_contact").group(:assignee_id).distinct.count(:lead_id).each do |id, count|
      @milestones[[ id, "first_contact" ]] = count
    end

    @activity_brokers = brokers.where(id: @started.keys | @finished.keys | @open.keys | @milestones.keys.map(&:first))
  end

  def load_presence(brokers, now)
    @roster = brokers.to_a
    shifts = Shift.where(broker_id: @roster.map(&:id))
    @open_shifts = shifts.open.index_by(&:broker_id)
    @ended_today = shifts.where(ended_at: now.beginning_of_day..now)
      .order(ended_at: :asc, id: :asc).index_by(&:broker_id)
  end
end
