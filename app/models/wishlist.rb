# wished が無限に溜まる問題への対策。
#
# 並びは日付から導出したシードのランダム。その日のうちは同じ並びになり、
# 日が変われば入れ替わる。シードは日付から計算するので保存する状態はゼロ。
module Wishlist
  # 今日の候補に出す種類。記事は「あとで読む」の一覧 (ReadLater) で扱うので外す。
  KINDS = (Subject::KINDS - [ ReadLater::KIND ]).freeze

  module_function

  def suggestions(on: Date.current, kind: nil, limit: 7)
    all(kind:).shuffle(random: Random.new(seed_for(on))).first(limit)
  end

  def all(kind: nil)
    CurrentState.with_status("wished").where(kind: KINDS).of_kind(kind)
                .includes(subject: { cover_attachment: :blob }).order(as_of: :asc).to_a
  end

  def seed_for(date) = date.to_time.to_i
end
