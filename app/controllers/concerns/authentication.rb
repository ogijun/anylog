# 画面は全部ログインが要る。開けるのは allow_unauthenticated_access を書いたものだけ。
# cookie は permanent: iPhone のホーム画面やショートカットから開くたびに入れ直さずに済むように。
# 期限はサーバの側で持つ (Session::IDLE_LIMIT のあいだ使わなければ切れる。パスワードを変えれば全部切れる)。
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private

  def require_authentication
    resume_session || request_authentication
  end

  def resume_session
    Current.session ||= find_session_by_cookie&.tap(&:touch_if_stale)
  end

  def find_session_by_cookie
    Session.active.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
  end

  # ブックマークレットの capture のように URL に値を載せて来たものは、ログインのあと同じ URL に戻す。
  # 覚えるのは画面の GET だけ (fetch や Turbo Frame の URL に戻っても画面にならない)。
  def request_authentication
    if (request.get? || request.head?) && request.format.html? && !turbo_frame_request?
      session[:return_to_after_authenticating] = return_to_url
    end
    redirect_to new_session_path
  end

  # 戻り先は session の cookie (4KB まで) に入れる。ブックマークレットはページ内のリンク (links) で
  # 8000 文字近くの URL を作るので、収まらないときは links を落とす (無くても capture は開ける)。
  RETURN_TO_LIMIT = 1500

  def return_to_url
    return request.url if request.url.bytesize <= RETURN_TO_LIMIT

    shorter = request.query_parameters.except("links")
    url = shorter.empty? ? request.base_url + request.path : "#{request.base_url}#{request.path}?#{shorter.to_query}"
    url if url.bytesize <= RETURN_TO_LIMIT
  end

  def after_authentication_url
    session.delete(:return_to_after_authenticating) || root_url
  end

  def start_new_session_for(user)
    reset_session
    user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip).tap do |session|
      Current.session = session
      cookies.signed.permanent[:session_id] = { value: session.id, httponly: true, same_site: :lax }
    end
  end

  def terminate_session
    Current.session.destroy
    cookies.delete(:session_id)
  end
end
