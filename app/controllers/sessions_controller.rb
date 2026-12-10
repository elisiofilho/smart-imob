class SessionsController < ApplicationController
  skip_before_action :authenticate, only: %i[ new create ]
  rate_limit to: 8, within: 3.minutes, only: :create, with: -> {
    flash.now.alert = "Muitas tentativas. Aguarde alguns minutos e tente novamente."
    render :new, status: :too_many_requests
  }

  def new
    redirect_to root_path if current_user
  end

  def create
    credentials = params.permit(:email, :password)
    @email = credentials[:email].to_s
    user = User.authenticate_by(email: @email, password: credentials[:password].to_s)

    if user&.active?
      reset_session
      session[:user_id] = user.id
      session[:user_version] = user.session_version
      redirect_to root_path, status: :see_other
    else
      flash.now.alert = "E-mail ou senha inválidos."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to new_session_path, status: :see_other
  end
end
