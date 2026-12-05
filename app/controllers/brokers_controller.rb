class BrokersController < ApplicationController
  before_action :require_manager

  def index
    @broker = User.new
    load_brokers
  end

  def create
    @broker = User.new(params.expect(user: [ :name, :email, :password ]))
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

  private

  def load_brokers
    @brokers = User.broker.order(:name, :id)
  end

  def render_invalid_broker
    @broker.password = nil
    load_brokers
    render :index, status: :unprocessable_entity
  end
end
