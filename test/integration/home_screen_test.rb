require "test_helper"

class HomeScreenTest < ActionDispatch::IntegrationTest
  test "manifest はログインしていなくても読める (ホーム画面に追加するのはログイン画面からでもよい)" do
    delete session_path
    get pwa_manifest_path(format: :json)

    assert_response :success
    manifest = response.parsed_body
    assert_equal "anylog", manifest["name"]
    assert_equal "standalone", manifest["display"]
    assert_equal "/", manifest["start_url"]
  end

  test "ログイン画面にも manifest とホーム画面のアイコンが付いている" do
    delete session_path
    get new_session_path

    assert_select "link[rel=manifest][href=?]", pwa_manifest_path(format: :json)
    assert_select "link[rel=apple-touch-icon][href=?]", "/apple-touch-icon.png"
  end
end
