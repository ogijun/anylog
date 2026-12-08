# 記事の「あとで読む」。capture の画面から一押しで、フォームを経ずに記録する。
#
# 名前 = ページのタイトル、媒体 = ホスト名、日付 = 今日、出どころなし。画像 (og:image) の取り込みは
# 呼び出し側 (RemoteImage)。同じ URL の記事は二重に作らない。URL は追跡用のパラメータ (utm_*) と
# # 以降を落としてから比べ、保存する。状態は持たない。
module ReadLater
  KIND = "article".freeze

  module_function

  # ほかのパラメータはデコードせずにそのまま残す (書き方が変わると同じ記事と分からなくなる)。
  def clean_url(url)
    uri = URI.parse(url.to_s.strip)
    uri.fragment = nil
    uri.query = uri.query&.split("&")&.reject { it.start_with?("utm_") }&.join("&").presence
    uri.to_s
  rescue URI::InvalidURIError
    url.to_s
  end

  def find(url) = Subject.where(kind: KIND).find_by("json_extract(external_ids, '$.url') = ?", url)

  # url は clean_url を通したもの。
  def add(url:, title:, on: Date.current)
    Recorder.start(
      subject: { kind: KIND, title: title.presence || url, creator: URI(url).host.delete_prefix("www."),
                 external_ids: { "url" => url } },
      event: { type: "wished", occurred_on: FuzzyTimestamp.from_date(on) }
    )
  end
end
