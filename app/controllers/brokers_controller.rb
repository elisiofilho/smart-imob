class BrokersController < ApplicationController
  before_action :require_manager

  def index
    @broker = User.new
    load_brokers
  end

  def show
    @broker = User.broker.find(params[:id])
    @access_events = @broker.broker_access_events.includes(:actor).order(created_at: :desc, id: :desc)
  end

  def create
    @broker = User.new(params.expect(user: [ :name, :email, :password, :profile_photo, :whatsapp_phone,
      :creci_number, :creci_state, :started_on ]))
    @broker.role = :broker

    if @broker.save
      redirect_to brokers_path, notice: "Corretor cadastrado.", status: :see_other
    else
      render_invalid_broker
    end
  rescue ActiveRecord::RecordNotUnique
    @broker.errors.add(:email, :taken)
    render_invalid_broker
  end

  def edit
    @broker = User.broker.find(params[:id])
  end

  def update
    @broker = User.broker.find(params[:id])
    attributes = params.expect(user: [ :name, :email, :password, :profile_photo, :whatsapp_phone,
      :creci_number, :creci_state, :started_on ]).to_h
    password_changed = attributes["password"].present?
    attributes.delete("password") unless password_changed
    attributes["session_version"] = @broker.session_version + 1 if password_changed

    if @broker.update(attributes)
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
    broker = User.broker.find(params[:id])
    broker.with_lock do
      if broker.active? != active
        broker.update!(active: active, session_version: broker.session_version + 1)
        broker.broker_access_events.create!(active: active, actor: current_user)
      end
    end

    redirect_to broker_path(broker), notice: notice, status: :see_other
  end

  def load_brokers
    @brokers = User.broker.order(:name, :id)
  end

  def render_invalid_broker
    @broker.password = nil
    load_brokers
    render :index, status: :unprocessable_entity
  end
end
