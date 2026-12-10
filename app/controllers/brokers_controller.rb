class BrokersController < ApplicationController
  before_action :require_admin

  def index
    load_brokers
  end

  def new
    @broker = User.new
    load_teams
  end

  def show
    @broker = User.find(params[:id])
    @access_events = @broker.broker_access_events.includes(:actor).order(created_at: :desc, id: :desc)
  end

  def create
    @broker = User.new(user_params)

    if apply_team_assignment && @broker.save
      sync_manager_team
      redirect_to brokers_path, notice: "Usuário cadastrado.", status: :see_other
    else
      render_invalid_broker
    end
  rescue ActiveRecord::RecordNotUnique
    @broker.errors.add(:email, :taken)
    render_invalid_broker
  end

  def edit
    @broker = User.find(params[:id])
  end

  def update
    @broker = User.find(params[:id])
    return head :forbidden if @broker == current_user && params.dig(:user, :role).present? && params.dig(:user, :role) != "admin"
    @previous_managed_team = @broker.managed_team if @broker.manager?
    attributes = user_params.to_h
    password_changed = attributes["password"].present?
    attributes.delete("password") unless password_changed
    attributes["session_version"] = @broker.session_version + 1 if password_changed

    @broker.assign_attributes(attributes)
    if apply_team_assignment && @broker.save
      sync_manager_team
      redirect_to brokers_path, notice: "Cadastro do corretor atualizado.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotUnique
    @broker.errors.add(:email, :taken)
    render :edit, status: :unprocessable_entity
  end

  def deactivate
    change_access(false, "Acesso do corretor desativado.")
  end

  def reactivate
    change_access(true, "Acesso do corretor reativado.")
  end

  private

  def change_access(active, notice)
    broker = User.find(params[:id])
    return head :forbidden if broker == current_user
    broker.with_lock do
      if broker.active? != active
        broker.update!(active: active, session_version: broker.session_version + 1)
        broker.broker_access_events.create!(active: active, actor: current_user)
      end
    end

    redirect_to broker_path(broker), notice: notice, status: :see_other
  end

  def load_brokers
    @brokers = User.where.not(role: :admin).or(User.where(role: :admin).where.not(id: current_user.id)).order(:name, :id)
  end

  def load_teams
    @teams = Team.order(:name)
  end

  def user_params
    params.expect(user: [ :name, :email, :password, :role, :team_id, :profile_photo, :whatsapp_phone,
      :creci_number, :creci_state, :started_on ])
  end

  def apply_team_assignment
    selected_team = Team.find_by(id: params.dig(:user, :team_id))
    if params.dig(:user, :team_id).present? && !selected_team
      @broker.errors.add(:team, "não encontrado")
      return false
    end

    @broker.team = (selected_team if @broker.manager? || @broker.broker? || @broker.sdr?)
    if @broker.manager? && selected_team&.manager_id.present? && selected_team.manager_id != @broker.id
      @broker.errors.add(:team, "já possui um gerente")
      return false
    end
    true
  end

  def sync_manager_team
    @previous_managed_team&.update!(manager: nil) if @previous_managed_team && @previous_managed_team.manager_id == @broker.id
    @broker.team.update!(manager: @broker) if @broker.manager? && @broker.team
  end

  def render_invalid_broker
    @broker.password = nil
    load_teams
    render :new, status: :unprocessable_entity
  end
end
