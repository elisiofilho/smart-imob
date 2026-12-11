class ShiftsController < ApplicationController
  PERIODS = { "week" => "Esta semana", "month" => "Este mês", "all" => "Todo o histórico" }.freeze

  before_action :require_broker, except: :index

  def index
    shifts = Shift.includes(:broker)
    users = User.where(role: %i[ broker sdr ])
    if current_user.broker? || current_user.sdr?
      shifts = shifts.where(broker: current_user)
      users = users.where(id: current_user.id)
      @open_shift = shifts.open.first
      @current_service = @open_shift&.service_sessions&.open&.first
    elsif current_user.manager?
      team_user_ids = User.where(team_id: current_user.managed_team&.id || -1).where(role: %i[ broker sdr ]).select(:id)
      shifts = shifts.where(broker_id: team_user_ids)
      users = users.where(id: team_user_ids)
    end
    @period = PERIODS.key?(params[:period]) ? params[:period] : "all"
    @period_label = PERIODS.fetch(@period)
    @period_from, @period_until = period_bounds
    @recent_shifts = shifts.order(started_at: :desc).limit(30)
    @shift_summaries = build_shift_summaries(users, shifts)
  end

  def create
    Shift.create!(broker: current_user, mode: params[:mode], started_at: Time.current)
    redirect_to shifts_path, notice: "Plantão iniciado.", status: :see_other
  rescue ActiveRecord::RecordNotUnique
    redirect_to shifts_path, alert: "Você já tem um plantão aberto.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    redirect_to shifts_path, alert: "Escolha uma modalidade de plantão válida.", status: :see_other
  end

  def finish
    Shift.where(broker: current_user).find(params[:id]).finish!
    redirect_to shifts_path, notice: "Plantão encerrado.", status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    redirect_to shifts_path, alert: error.record.errors.full_messages.to_sentence, status: :see_other
  end

  private

  def build_shift_summaries(users, shifts)
    user_ids = users.select(:id)
    service_sessions = ServiceSession.joins(:shift).where(shifts: { broker_id: user_ids })
    service_sessions = service_sessions.where(started_at: @period_from...@period_until) if @period_from
    service_counts = service_sessions.group("shifts.broker_id").count

    all_shifts = shifts.unscope(:includes)
    open_groups = all_shifts.open.to_a.group_by(&:broker_id)
    if @period_from
      period_shifts = all_shifts.where(started_at: @period_from...@period_until)
      completed_shifts = all_shifts.where.not(ended_at: nil)
        .where("started_at < ? AND ended_at > ?", @period_until, @period_from)
    else
      period_shifts = all_shifts
      completed_shifts = all_shifts.where.not(ended_at: nil)
    end
    shift_groups = period_shifts.to_a.group_by(&:broker_id)
    completed_groups = completed_shifts.to_a.group_by(&:broker_id)

    users.order(:name).map do |user|
      user_shifts = shift_groups.fetch(user.id, [])
      user_completed_shifts = completed_groups.fetch(user.id, [])
      {
        user: user,
        shift_count: user_shifts.size,
        completed_hours: user_completed_shifts.sum { |shift| completed_seconds(shift) } / 3600.0,
        service_count: service_counts.fetch(user.id, 0),
        open_shift: open_groups.fetch(user.id, []).max_by(&:started_at)
      }
    end
  end

  def period_bounds
    case @period
    when "week"
      [ Time.current.beginning_of_week, Time.current.beginning_of_week + 1.week ]
    when "month"
      [ Time.current.beginning_of_month, Time.current.beginning_of_month + 1.month ]
    end
  end

  def completed_seconds(shift)
    starts_at = @period_from ? [ shift.started_at, @period_from ].max : shift.started_at
    ends_at = @period_until ? [ shift.ended_at, @period_until ].min : shift.ended_at
    [ ends_at - starts_at, 0 ].max
  end
end
