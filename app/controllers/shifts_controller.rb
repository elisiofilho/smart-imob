class ShiftsController < ApplicationController
  before_action :require_broker, except: :index

  def index
    shifts = Shift.includes(:broker)
    if current_user.broker?
      shifts = shifts.where(broker: current_user)
      @open_shift = shifts.open.first
      @current_service = @open_shift&.service_sessions&.open&.first
    end
    @recent_shifts = shifts.order(started_at: :desc).limit(30)
  end

  def create
    Shift.create!(broker: current_user, mode: params[:mode], started_at: Time.current)
    redirect_to shifts_path, notice: "Plantão iniciado.", status: :see_other
  rescue ActiveRecord::RecordNotUnique
    redirect_to shifts_path, alert: "Você já tem um plantão aberto.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    redirect_to shifts_path, alert: "Escolha In loco ou Remoto.", status: :see_other
  end

  def finish
    Shift.where(broker: current_user).find(params[:id]).finish!
    redirect_to shifts_path, notice: "Plantão encerrado.", status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    redirect_to shifts_path, alert: error.record.errors.full_messages.to_sentence, status: :see_other
  end
end
