require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  # test_helper が既定でログインさせるので、ここではまずログアウトから始める。
  setup { delete session_path }

  test "ログインしていなければ、どの画面もログインの画面に送られる" do
    get root_path
    assert_redirected_to new_session_path

    get capture_path(url: "https://example.com/")
    assert_redirected_to new_session_path

    get fuzzy_date_path(q: "2026-03")
    assert_redirected_to new_session_path
  end

  test "ログインしていなければ記録できない" do
    assert_no_difference -> { Subject.count } do
      post books_path, params: { subject: { title: "架空の本" } }
    end
    assert_redirected_to new_session_path
  end

  test "ログインの画面とヘルスチェックはログインなしで開ける" do
    get new_session_path
    assert_response :success
    assert_select "form[action=?] input[name=password]", session_path

    get rails_health_check_path
    assert_response :success
  end

  test "ログインすると、元の画面 (ブックマークレットの capture など) に戻る" do
    capture = capture_path(url: "https://example.com/page", title: "架空のページ")
    get capture
    assert_redirected_to new_session_path

    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }
    assert_redirected_to "http://www.example.com#{capture}"

    follow_redirect!
    assert_response :success
  end

  test "ブックマークレットの長い URL (ページ内のリンクで 8000 文字近く) でも、ログインのあと capture に戻る" do
    links = Array.new(60) { |i| [ "https://example.com/very/long/path/#{i}/#{"x" * 60}", "リンク#{i}" ] }
    get capture_path(url: "https://example.com/page", title: "架空のページ", links: links.to_json)
    assert_redirected_to new_session_path

    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }
    # cookie に収まらないページ内のリンクは落とし、ページそのものは引き継ぐ。
    assert_redirected_to "http://www.example.com#{capture_path(url: "https://example.com/page", title: "架空のページ")}"
  end

  test "メールアドレスは大文字や前後の空白があっても通る" do
    post session_path, params: { email_address: "  #{OWNER_EMAIL.upcase} ", password: OWNER_PASSWORD }
    assert_redirected_to root_url
  end

  test "パスワードが違えばログインできない" do
    post session_path, params: { email_address: OWNER_EMAIL, password: "wrong" }
    assert_redirected_to new_session_path
    follow_redirect!
    assert_select ".alert"

    get root_path
    assert_redirected_to new_session_path
  end

  test "メールアドレスやパスワードの欄が無い POST でも 500 にならず、ログインできないだけ" do
    post session_path, params: { email_address: OWNER_EMAIL }
    assert_redirected_to new_session_path

    post session_path
    assert_redirected_to new_session_path
  end

  test "画面ではない GET (fetch など) では戻り先を覚えない" do
    get root_path
    get fuzzy_date_path(q: "2026-03"), headers: { "Accept" => "application/json" }

    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }
    assert_redirected_to "http://www.example.com/"
  end

  test "90日使わなかったログインは切れる" do
    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }

    travel 91.days do
      get root_path
      assert_redirected_to new_session_path
    end
  end

  test "使っているあいだはログインが続く" do
    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }

    travel 60.days do
      get root_path
      assert_response :success
    end
    travel 120.days do
      get root_path
      assert_response :success
    end
  end

  test "パスワードを変えると、ほかの端末のログインも切れる" do
    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }
    User.sole.update!(password: "another-long-password")

    get root_path
    assert_redirected_to new_session_path
  end

  test "ログインの cookie は期限付きで残る (iPhone で毎回入れずに済む)" do
    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }

    set_cookie = Array(response.headers["Set-Cookie"]).join("\n")
    assert_match(/session_id=[^;\n]+;[^\n]*expires=/i, set_cookie)
    assert_match(/session_id=[^\n]*httponly/i, set_cookie)
  end

  test "ログアウトすると、次からはログインの画面に送られる" do
    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }
    get root_path
    assert_response :success
    assert_select "header form[action=?] button", session_path, text: "ログアウト"

    delete session_path
    assert_redirected_to new_session_path

    get root_path
    assert_redirected_to new_session_path
  end
end
