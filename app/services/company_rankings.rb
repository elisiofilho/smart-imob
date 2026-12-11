class CompanyRankings
  PERIODS = { "day" => "Hoje", "week" => "Esta semana", "month" => "Este mês", "all" => "Todo o histórico" }.freeze

  attr_reader :period, :from, :as_of, :rows

  def initialize(period: "month", as_of: Time.current)
    @period = PERIODS.key?(period) ? period : "month"
    @as_of = as_of
    @from = case @period
    when "day" then as_of.beginning_of_day
    when "month" then as_of.beginning_of_month
    when "week" then as_of.beginning_of_week
    end
    events = LeadEvent.where(kind: "stage_changed")
    sessions = ServiceSession.joins(:shift).where.not(ended_at: nil)
      .where.not(outcome: ServiceSession::REASSIGNED)
    events = events.where(occurred_at: @from..as_of) if @from
    sessions = sessions.where(ended_at: @from..as_of) if @from
    sales = events.where("details->>'to' = ?", "won").where(assignee_id: User.broker.select(:id))
      .group(:assignee_id).distinct.count(:lead_id)
    services = sessions.group("shifts.broker_id").count

    @rows = User.where(role: %i[broker sdr]).order(:name).filter_map do |user|
      count = services.fetch(user.id, 0)
      wins = sales.fetch(user.id, 0)
      next if count.zero? && wins.zero?

      { name: user.name, id: user.id, role: User::ROLES.fetch(user.role),
        sales: wins, services: count, conversion: count.positive? ? wins.fdiv(count) * 100 : nil }
    end
  end

  def period_label
    PERIODS.fetch(period)
  end

  def sales_ranking
    rank(rows.select { |row| row[:sales].positive? }, :sales).take_while { |row| row[:position] <= 3 }
  end

  def service_ranking
    rank(rows.select { |row| row[:services].positive? || row[:sales].positive? }, :services)
  end

  private

  def rank(entries, metric)
    previous = nil
    position = 0
    entries.sort_by { |row| [ -row[metric], row[:name].downcase, row[:id] ] }.map.with_index do |row, index|
      position = index + 1 if row[metric] != previous
      previous = row[metric]
      row.merge(position: position)
    end
  end
end
