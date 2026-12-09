require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "ユーザーは1人だけ。2人目は作れない" do
    User.create!(email_address: "first@example.com", password: "a-long-password")

    second = User.new(email_address: "second@example.com", password: "a-long-password")
    assert_not second.valid?
    assert_includes second.errors[:base], "ユーザーは1人だけ"
  end

  test "メールアドレスは前後の空白を取り、小文字にする" do
    user = User.create!(email_address: "  Owner@Example.COM ", password: "a-long-password")
    assert_equal "owner@example.com", user.email_address
  end

  test "パスワードは12文字以上" do
    user = User.new(email_address: "owner@example.com", password: "short-pass")
    assert_not user.valid?
    assert user.errors[:password].any?
  end

  test "パスワードで認証できる" do
    User.create!(email_address: "owner@example.com", password: "a-long-password")

    assert User.authenticate_by(email_address: "owner@example.com", password: "a-long-password")
    assert_nil User.authenticate_by(email_address: "owner@example.com", password: "wrong")
  end
end
