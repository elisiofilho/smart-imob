module DashboardHelper
  def active_duration(milliseconds)
    seconds = milliseconds / 1000
    hours, remainder = seconds.divmod(3600)
    minutes, seconds = remainder.divmod(60)
    "#{hours}h #{minutes}min #{seconds}s"
  end
end
