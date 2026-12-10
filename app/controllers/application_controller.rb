class ApplicationController < ActionController::Base
  allow_browser versions: :modern
  stale_when_importmap_changes

  before_action :authenticate
  helper_method :current_user

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id], active: true, session_version: session[:user_version] || 0) if session[:user_id]
  end

  def authenticate
    redirect_to new_session_path, status: :see_other unless current_user
  end

  def require_broker
    head :forbidden unless current_user.broker? || current_user.sdr?
  end

  def require_manager
    head :forbidden unless current_user.admin? || current_user.supervisor? || current_user.manager?
  end

  def require_supervisor
    head :forbidden unless current_user.admin? || current_user.supervisor?
  end

  def require_admin
    head :forbidden unless current_user.admin?
  end

  def require_lead_operator
    head :forbidden unless current_user.admin? || current_user.supervisor? || current_user.broker? || current_user.sdr?
  end
end
