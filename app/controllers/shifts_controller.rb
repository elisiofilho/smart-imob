class ShiftsController < ApplicationController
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
    scoped_shifts = shifts.unscope(:includes).to_a
    service_counts = ServiceSession.joins(:shift).where(shift_id: scoped_shifts.map(&:id)).group("shifts.broker_id").count
    shift_groups = scoped_shifts.group_by(&:broker_id)

    users.order(:name).map do |user|
      user_shifts = shift_groups.fetch(user.id, [])
      completed_shifts = user_shifts.select(&:ended_at?)
      {
        user: user,
        shift_count: user_shifts.size,
        completed_hours: completed_shifts.sum { |shift| shift.ended_at - shift.started_at } / 3600,
        service_count: service_counts.fetch(user.id, 0),
        open_shift: user_shifts.find { |shift| shift.ended_at.nil? }
      }
    end
  end
end
