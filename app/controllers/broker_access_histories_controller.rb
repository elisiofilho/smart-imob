class BrokerAccessHistoriesController < ApplicationController
  before_action :require_manager

  def show
    @broker = User.broker.find(params[:broker_id])
    @events = @broker.broker_access_events.includes(:actor).order(created_at: :desc, id: :desc)
  end
end
