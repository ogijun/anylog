class SessionsController < ApplicationController
  allow_unauthenticated_access only: [ :new, :create ]
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to new_session_path, alert: "しばらく待ってからもう一度" }

  def new
  end

  def create
    if (user = authenticate)
      return_to = after_authentication_url
      start_new_session_for user
      redirect_to return_to
    else
      redirect_to new_session_path, alert: "メールアドレスかパスワードが違う"
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end

  private

  # 欄が欠けた POST は authenticate_by が ArgumentError を出すので、ここで「違う」に落とす。
  def authenticate
    email_address, password = params.values_at(:email_address, :password)
    return if email_address.blank? || password.blank?

    User.authenticate_by(email_address: email_address.to_s, password: password.to_s)
  end
end
