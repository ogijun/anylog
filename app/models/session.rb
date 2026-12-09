# ログインしている端末1つ。使わないまま IDLE_LIMIT が過ぎたら切れる。
class Session < ApplicationRecord
  IDLE_LIMIT = 90.days

  belongs_to :user

  scope :active, -> { where(updated_at: IDLE_LIMIT.ago..) }

  # 使ったことを記録する。書き込みを1日1回に抑える。
  def touch_if_stale
    touch if updated_at < 1.day.ago
  end
end
