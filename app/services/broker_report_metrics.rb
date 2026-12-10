class BrokerReportMetrics
  attr_reader :opportunities, :converted, :shifts_by_mode, :shift_seconds_by_mode,
    :open_shifts, :started_services, :finished_services, :active_service_seconds

  def initialize(broker:, period:, events:, now: Time.current)
    new_opportunities = events.where(kind: %w[ registered assigned ]).select(:lead_id)
    @opportunities = events.where(kind: %w[ registered assigned ]).distinct.count(:lead_id)
    @converted = events.where(kind: "stage_changed", lead_id: new_opportunities)
      .where("details->>'to' = ?", "won").distinct.count(:lead_id)

    from = period.begin.beginning_of_day
    cutoff = [ (period.end + 1).beginning_of_day, now ].min
    @shifts_by_mode = Hash.new(0)
    @shift_seconds_by_mode = Hash.new(0)
    @open_shifts = 0
    @started_services = @finished_services = @active_service_seconds = 0
    return if cutoff <= from

    shifts = Shift.where(broker: broker).where(started_at: ...cutoff)
    shifts.where("ended_at IS NULL OR ended_at > ?", from).pluck(:mode, :started_at, :ended_at).each do |mode, started_at, ended_at|
      @shifts_by_mode[mode] += 1
      if ended_at && ended_at < cutoff
        @shift_seconds_by_mode[mode] += (ended_at - [ started_at, from ].max).to_i
      else
        @open_shifts += 1
      end
    end

    services = ServiceSession.where(shift_id: shifts.select(:id))
    @started_services = services.where(started_at: from...cutoff).count
    closed = services.where(ended_at: from...cutoff)
    @finished_services = closed.count
    @active_service_seconds = closed.sum(:active_milliseconds) / 1000
  end

  def conversion_rate
    return if opportunities.zero?

    converted.fdiv(opportunities) * 100
  end
end
