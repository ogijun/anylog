# ただ1人の持ち主。新規登録の画面は無く、bin/rails runner で作る (DESIGN.md「認証」)。
class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validate :only_one, on: :create
  validates :password, length: { minimum: 12 }, allow_nil: true

  # パスワードを変えたら、どの端末のログインも切る (なくした iPhone に残った cookie を無効にする手段)。
  after_update { sessions.delete_all if saved_change_to_password_digest? }

  private

  def only_one
    errors.add(:base, "ユーザーは1人だけ") if User.exists?
  end
end
