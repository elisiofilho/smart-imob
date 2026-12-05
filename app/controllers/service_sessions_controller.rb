class ServiceSessionsController < ApplicationController
  before_action :require_broker
  before_action :load_lead

  rescue_from ActiveRecord::RecordInvalid do |error|
    redirect_to @lead, alert: error.record.errors.full_messages.to_sentence, status: :see_other
  end

  def create
    ServiceSession.start!(lead: @lead, broker: current_user)
    redirect_to @lead, notice: "Atendimento iniciado.", status: :see_other
  rescue ActiveRecord::RecordNotUnique
    redirect_to @lead, alert: "Já existe um atendimento em aberto para este lead ou plantão.", status: :see_other
  end

  def pause
    change_session(&:pause!)
  end

  def resume
    change_session(&:resume!)
  end

  def finish
    unless ServiceSession::OUTCOMES.key?(params[:outcome])
      return redirect_to @lead, alert: "Selecione o desfecho do atendimento.", status: :see_other
    end

    change_session { |service| service.finish!(outcome: params[:outcome]) }
  end

  private

  def load_lead
    @lead = Lead.visible_to(current_user).find(params[:lead_id])
  end

  def change_session
    @lead.with_lock do
      raise ActiveRecord::RecordNotFound unless @lead.assignee_id == current_user.id

      service = @lead.service_sessions.joins(:shift).where(shifts: { broker_id: current_user.id }).find(params[:id])
      yield service unless service.ended_at?
    end
    redirect_to @lead, status: :see_other
  end
end
