class TeamsController < ApplicationController
  before_action :require_supervisor

  def index
    @teams = Team.includes(:manager, :users).order(:name)
    @team = Team.new
  end

  def create
    @team = Team.new(name: params.expect(team: [ :name ])[:name])
    if @team.save
      redirect_to teams_path, notice: "Time cadastrado.", status: :see_other
    else
      @teams = Team.includes(:manager, :users).order(:name)
      render :index, status: :unprocessable_entity
    end
  end
end
