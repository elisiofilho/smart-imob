class RankingsController < ApplicationController
  def show
    @rankings = CompanyRankings.new(period: params[:period])
    @sales = @rankings.sales_ranking
    @services = @rankings.service_ranking
  end
end
