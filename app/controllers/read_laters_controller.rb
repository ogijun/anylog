# 記事の「あとで読む」。一覧と、capture の画面のボタンからの一押し (記録して記事の詳細ページへ)。
class ReadLatersController < ApplicationController
  def show
    @articles = ReadLater.list
  end

  def create
    p = params.expect(subject: [ :url, :title ])
    url = ReadLater.clean_url(p[:url])
    return redirect_to root_path, status: :see_other, alert: "http(s) の URL ではない" unless HttpUrl.valid?(url)

    existing = ReadLater.find(url)
    return redirect_to existing, status: :see_other, notice: "もう記録してある" if existing

    article = ReadLater.add(url:, title: p[:title]).subject
    redirect_to article, status: :see_other, notice: [ "あとで読むに入れた", attach_captured_cover(article) ].compact.join("。")
  end
end
