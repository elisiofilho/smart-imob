module DashboardHelper
  def dashboard_duration(seconds)
    return "—" if seconds.nil?

    hours, remainder = seconds.to_i.divmod(3600)
    minutes, seconds = remainder.divmod(60)
    format("%02d:%02d:%02d", hours, minutes, seconds)
  end

  def active_duration(milliseconds)
    seconds = milliseconds / 1000
    hours, remainder = seconds.divmod(3600)
    minutes, seconds = remainder.divmod(60)
    "#{hours}h #{minutes}min #{seconds}s"
  end
end
