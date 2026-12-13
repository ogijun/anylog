require "test_helper"

class CaptureFlowTest < ActionDispatch::IntegrationTest
  MAPS_URL = "https://www.google.com/maps/place/%E8%8A%A6%E5%B1%8B%E3%81%AE%E5%89%B2%E7%83%B9/" \
             "@34.72,135.30,17z/data=!3m1!4b1!8m2!3d34.7275!4d135.305"

  test "認識できたら値を埋めたその種類のフォームへ飛ぶ" do
    get capture_path(url: MAPS_URL, title: "芦屋の割烹 - Google マップ")

    assert_redirected_to new_place_path(subject: { title: "芦屋の割烹", lat: "34.7275", lng: "135.305", url: MAPS_URL })
    follow_redirect!
    assert_select "input[name='subject[title]'][value=?]", "芦屋の割烹"
    assert_select "input[name='subject[lat]'][value=?]", "34.7275"
    assert_select "input[name='subject[url]'][value=?]", MAPS_URL
  end

  test "認識できなければ種類を選ばせ、タイトルと URL を引き継ぐ" do
    get capture_path(url: "https://example.com/x", title: "何かのページ")

    assert_response :success
    assert_select "a[href=?]", new_book_path(subject: { title: "何かのページ", url: "https://example.com/x" })
    assert_select "a[href=?]", new_film_path(subject: { title: "何かのページ", url: "https://example.com/x" })
    assert_select "a[href=?]", new_dish_path(subject: { title: "何かのページ", recipe_url: "https://example.com/x" })
    assert_select "a[href=?]", new_place_path(subject: { title: "何かのページ", url: "https://example.com/x" })
    assert_select "a[href=?]", new_video_path(subject: { title: "何かのページ", url: "https://example.com/x" })
    assert_select "a[href=?]", new_article_path(subject: { title: "何かのページ", url: "https://example.com/x" })
  end

  test "記事を選んだときは、出どころのページでもページそのものを記事の URL にする" do
    get capture_path(url: "https://blog.example.com/posts/1", title: "ある日のブログ", type: "article",
                     image: "https://blog.example.com/header.png")

    assert_select ".kind-choice a[href=?]", new_article_path(subject: { title: "ある日のブログ", url: "https://blog.example.com/posts/1",
                                                                         image_url: "https://blog.example.com/header.png" })
    assert_select ".kind-choice a[href=?]", new_place_path(subject: { title: "", image_url: "https://blog.example.com/header.png" },
                                                           source_url: "https://blog.example.com/posts/1")
  end

  test "括弧の無い Wikipedia 記事は種類を選ばせ、名前から接尾辞を外す" do
    url = "https://ja.wikipedia.org/wiki/%E7%B4%B0%E9%9B%AA"
    get capture_path(url:, title: "細雪 - Wikipedia")

    assert_response :success
    assert_select "a[href=?]", new_book_path(subject: { title: "細雪", url: })
  end

  test "6つのフォームはどれも subject パラメータで値が埋まる" do
    get new_article_path(subject: { title: "架空の町の喫茶店めぐり", creator: "架空タイムズ", url: "https://news.example.com/a/1" })
    assert_select "input[name='subject[creator]'][value=?]", "架空タイムズ"
    assert_select "input[name='subject[url]'][value=?]", "https://news.example.com/a/1"

    get new_book_path(subject: { title: "細雪", creator: "谷崎潤一郎", isbn: "9784101005058", url: "https://example.com/b" })
    assert_select "input[name='subject[isbn]'][value=?]", "9784101005058"
    assert_select "input[name='subject[url]'][value=?]", "https://example.com/b"

    get new_film_path(subject: { title: "細雪 (1983)", url: "https://example.com/f" })
    assert_select "input[name='subject[title]'][value=?]", "細雪 (1983)"
    assert_select "input[name='subject[url]'][value=?]", "https://example.com/f"

    get new_dish_path(subject: { title: "鯛の子の煮付け", recipe_url: "https://example.com/d" })
    assert_select "input[name='subject[recipe_url]'][value=?]", "https://example.com/d"

    get new_video_path(subject: { title: "細雪を読む", creator: "読書チャンネル", url: "https://example.com/v" })
    assert_select "input[name='subject[creator]'][value=?]", "読書チャンネル"
    assert_select "input[name='subject[url]'][value=?]", "https://example.com/v"

    get new_place_path(subject: { title: "芦屋の割烹" })
    assert_select "input[name='subject[title]'][value=?]", "芦屋の割烹"
  end

  test "埋めるだけで保存はしない" do
    assert_no_difference "Subject.count" do
      get capture_path(url: MAPS_URL)
      follow_redirect!
    end
  end

  test "記録すると元 URL が external_ids に入る" do
    post books_path, params: {
      subject: { title: "細雪", url: "https://example.com/b" },
      event: { type: "wished", occurred_on: "2026/1/1" }
    }

    assert_equal "https://example.com/b", Subject.find_by!(title: "細雪").external_ids["url"]
  end

  test "ブックマークレットは /capture に URL とタイトルを送る" do
    get bookmarklet_path

    assert_response :success
    assert_select "a[href^='javascript:'][href*=?]", "#{capture_url.to_json} + \"?url=\""
  end

  test "iPhone のショートカットの作り方に、このサーバの /capture の URL が書いてある" do
    get bookmarklet_path

    assert_select "#iphone"
    assert_select "ol.steps code", "#{capture_url}?url="
  end

  test "ブックマークレットは選んだ文字とページ内のリンクも送り、改行を含まない1行になっている" do
    get bookmarklet_path
    href = css_select("a[href^='javascript:']").sole["href"]

    assert_includes href, "&selection="
    assert_includes href, "&links="
    assert_no_match(/\n/, href)
  end

  test "ブックマークレットはページの og:image も送る" do
    get bookmarklet_path
    assert_select "a[href^='javascript:'][href*='og:image'][href*='twitter:image'][href*='&image=']"
  end

  test "送られてきた画像は、認識できたときも種類を選ばせるときも引き継ぐ" do
    image = "https://img.example.com/a.jpg"
    get capture_path(url: MAPS_URL, title: "芦屋の割烹 - Google マップ", image:)
    assert_redirected_to new_place_path(subject: { title: "芦屋の割烹", lat: "34.7275", lng: "135.305", url: MAPS_URL, image_url: image })

    get capture_path(url: "https://example.com/x", title: "何かのページ", image:)
    assert_select "a[href=?]", new_book_path(subject: { title: "何かのページ", url: "https://example.com/x", image_url: image })
    assert_select "a[href=?]", new_dish_path(subject: { title: "何かのページ", recipe_url: "https://example.com/x", image_url: image })
  end

  test "認識器が決めた画像はページの og:image より優先する (YouTube はサイト内移動で og:image がロゴのまま残る)" do
    get capture_path(url: "https://www.youtube.com/watch?v=dQw4w9WgXcQ", title: "細雪を読む - YouTube",
                     image: "https://www.youtube.com/img/desktop/yt_1200.png")
    assert_redirected_to new_video_path(subject: { title: "細雪を読む", url: "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
                                                   image_url: "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg" })
  end

  BLOG = "https://blog.example.com/posts/1".freeze

  def capture_blog(**params)
    get capture_path(url: BLOG, title: "今月読んだ本 | ある日のブログ", image: "https://blog.example.com/header.png", **params)
  end

  test "ページ内のリンクから見つけたものを候補に出し、ページは出どころにする" do
    capture_blog(links: [ [ "https://blog.example.com/about", "about" ],
                          [ "https://www.amazon.co.jp/dp/4101005052", "細雪 (新潮文庫)" ] ].to_json)

    assert_response :success
    assert_select ".candidates a[href=?]", new_book_path(subject: { title: "細雪 (新潮文庫)", isbn: "9784101005058",
                                                                    url: "https://www.amazon.co.jp/dp/4101005052" },
                                                         source_url: BLOG), text: /細雪/
  end

  test "X の投稿: リンクは t.co でも文字の URL で本を見つけ、名前は投稿の『』から取る" do
    tweet = "https://x.com/someone/status/1"
    get capture_path(url: tweet, title: 'Someone on X: "新刊『細雪 上巻』が出ます https://t.co/xTpSKCcmAO" / X',
                     links: [ [ "https://t.co/xTpSKCcmAO", "https://amazon.co.jp/dp/4101005052" ] ].to_json)

    assert_select ".candidates a[href=?]", new_book_path(subject: { title: "細雪 上巻", isbn: "9784101005058",
                                                                    url: "https://www.amazon.co.jp/dp/4101005052" },
                                                         source_url: tweet)
  end

  test "短縮 URL の行き先も調べて候補を探す" do
    original = ShortLink.method(:expand_all)
    ShortLink.define_singleton_method(:expand_all) { |urls, **| urls.select { ShortLink.short?(it) }.to_h { [ it, "https://www.amazon.co.jp/dp/4101005052" ] } }
    get capture_path(url: "https://x.com/someone/status/1", title: '"新刊『細雪』" / X',
                     links: [ [ "https://t.co/abc", "amazon.co.jp/dp/41010…" ] ].to_json)

    assert_select ".candidates a[href=?]", new_book_path(subject: { title: "細雪", isbn: "9784101005058",
                                                                    url: "https://www.amazon.co.jp/dp/4101005052" },
                                                         source_url: "https://x.com/someone/status/1")
  ensure
    ShortLink.define_singleton_method(:expand_all, original)
  end

  test "渡された URL そのものが短縮 URL なら、行き先で判定する (アプリの共有シートは短縮 URL を渡す)" do
    original = ShortLink.method(:expand_all)
    ShortLink.define_singleton_method(:expand_all) { |urls, **| urls.select { ShortLink.short?(it) }.to_h { [ it, "https://www.amazon.co.jp/dp/4101005052" ] } }
    get capture_path(url: "https://amzn.asia/d/abc123")

    assert_redirected_to new_book_path(subject: { isbn: "9784101005058", url: "https://www.amazon.co.jp/dp/4101005052" })
  ensure
    ShortLink.define_singleton_method(:expand_all, original)
  end

  test "Google マップアプリの共有リンクを iPhone で展開した URL から、店のフォームを開く" do
    # share.google をショートカットの「URL を展開」で解いた形 (店名は架空)。
    url = "https://www.google.com/search?kgmid=/g/1tabc0de&hl=ja-JP&q=%E6%9E%B6%E7%A9%BA%E5%96%AB%E8%8C%B6+%E6%9C%A8%E6%BC%8F%E3%82%8C%E6%97%A5(%E3%81%93%E3%82%82%E3%82%8C%E3%81%B3)" \
          "&shem=epsd1,ltae&shndl=30&source=sh/x/loc/osrp/m5/1&kgs=0123456789abcdef&utm_source=epsd1,ltae,sh/x/loc/osrp/m5/1"
    get capture_path(url:)

    assert_redirected_to new_place_path(subject: { title: "架空喫茶 木漏れ日",
                                                   url: "https://www.google.com/search?kgmid=%2Fg%2F1tabc0de&q=%E6%9E%B6%E7%A9%BA%E5%96%AB%E8%8C%B6+%E6%9C%A8%E6%BC%8F%E3%82%8C%E6%97%A5%28%E3%81%93%E3%82%82%E3%82%8C%E3%81%B3%29" })
  end

  test "短縮 URL でなければ問い合わせない" do
    original = ShortLink.method(:expand_all)
    ShortLink.define_singleton_method(:expand_all) { |urls, **| urls.select { ShortLink.short?(it) }.to_h { [ it, "https://example.com/long" ] } }
    get capture_path(url: "https://example.com/x", title: "何かのページ")

    assert_select "a[href=?]", new_book_path(subject: { title: "何かのページ", url: "https://example.com/x" })
  ensure
    ShortLink.define_singleton_method(:expand_all, original)
  end

  test "文字を選んで押したら、それを名前にし、ページは出どころにする (ページの画像は候補に出す)" do
    capture_blog(selection: "  細雪  ")

    assert_select ".kind-choice a[href=?]", new_book_path(subject: { title: "細雪", image_url: "https://blog.example.com/header.png" },
                                                          source_url: BLOG)
  end

  test "何も選ばずリンクからも見つからなければ、今までどおりページそのものを対象にする" do
    capture_blog

    assert_select ".candidates", 0
    assert_select ".kind-choice a[href=?]", new_book_path(subject: { title: "今月読んだ本 | ある日のブログ", url: BLOG,
                                                                     image_url: "https://blog.example.com/header.png" })
  end

  THREADS = "https://www.threads.com/@someone/post/Abc123".freeze

  test "SNS の投稿は、文字を選んでいなくても出どころにし、名前は空欄、投稿の画像は候補に出す" do
    get capture_path(url: THREADS, title: "大森駅前にビストロがオープンしていた。『本物』のお味。",
                     image: "https://cdn.example.com/post.jpg")

    assert_select ".kind-choice a[href=?]", new_place_path(subject: { title: "", image_url: "https://cdn.example.com/post.jpg" },
                                                           source_url: THREADS)
  end

  test "og:type が article のページも出どころにする。website なら今までどおりページそのもの" do
    get capture_path(url: BLOG, title: "ある日のブログ", type: "article")
    assert_select ".kind-choice a[href=?]", new_place_path(subject: { title: "" }, source_url: BLOG)

    get capture_path(url: "https://bistro.example.com/", title: "ビストロ", type: "website")
    assert_select ".kind-choice a[href=?]", new_place_path(subject: { title: "ビストロ", url: "https://bistro.example.com/" })
  end

  test "出どころにしたとき、『』を名前に使うのは本だけ" do
    get capture_path(url: THREADS, title: "新刊『細雪』を読んだ")
    assert_select ".kind-choice a[href=?]", new_book_path(subject: { title: "細雪" }, source_url: THREADS)
    assert_select ".kind-choice a[href=?]", new_place_path(subject: { title: "" }, source_url: THREADS)
  end

  test "ブックマークレットは og:type も送る" do
    get bookmarklet_path
    assert_includes css_select("a[href^='javascript:']").sole["href"], "&type="
  end

  test "X のプロフィール: 場所の検索リンクから住所を、タイトルから店名を取り、Google マップで探すリンクも出す" do
    profile = "https://x.com/honkbooks"
    address = "東京都新宿区神楽坂1-2-3"
    maps = "https://www.google.com/maps/search/?api=1&query=#{CGI.escape(address)}"
    get capture_path(url: profile, title: "(2) コ本や honkbooks (@honkbooks) / X", links: [ [ maps, "" ] ].to_json)

    assert_select ".candidates a[href=?]", new_place_path(subject: { title: "コ本や honkbooks", address:, url: maps }, source_url: profile)
    search = "https://www.google.com/maps/search/?api=1&query=#{CGI.escape("コ本や honkbooks #{address}")}"
    assert_select ".candidates a[href=?][target=_blank]", search, text: "Google マップで探す"
    assert_select ".kind-choice a[href=?]", new_place_path(subject: { title: "コ本や honkbooks" }, source_url: profile)
  end

  test "リンクの JSON が壊れていても落ちない" do
    capture_blog(links: "{broken")
    assert_response :success
  end

  test "画像が無い・http(s) でないときは引き継がない" do
    get capture_path(url: MAPS_URL, title: "芦屋の割烹 - Google マップ", image: "")
    assert_redirected_to new_place_path(subject: { title: "芦屋の割烹", lat: "34.7275", lng: "135.305", url: MAPS_URL })

    get capture_path(url: MAPS_URL, title: "芦屋の割烹 - Google マップ", image: "javascript:alert(1)")
    assert_redirected_to new_place_path(subject: { title: "芦屋の割烹", lat: "34.7275", lng: "135.305", url: MAPS_URL })
  end
end
