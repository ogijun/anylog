require "test_helper"

class ReadLaterFlowTest < ActionDispatch::IntegrationTest
  PNG = Rails.root.join("test/fixtures/files/cover.png")
  PAGE = "https://news.example.com/articles/42?utm_source=feed&utm_medium=rss#comments".freeze
  CLEAN = "https://news.example.com/articles/42".freeze
  IMAGE = "https://img.example.com/og.jpg".freeze

  def tap_read_later(url: PAGE, title: "架空の町の喫茶店めぐり", image_url: IMAGE)
    post read_later_path, params: { subject: { url:, title:, image_url: }.compact }
  end

  # 外部への通信の代わりに、決まった画像を返す。
  def with_remote_image
    original = RemoteImage.method(:fetch)
    RemoteImage.define_singleton_method(:fetch) do |_url, **|
      RemoteImage::Fetched.new(io: PNG.open, content_type: "image/png", filename: "cover.png")
    end
    yield
  ensure
    RemoteImage.define_singleton_method(:fetch, original)
  end

  test "capture の画面の一番上に、ページそのものを送る「あとで読む」ボタンがある" do
    get capture_path(url: PAGE, title: "架空の町の喫茶店めぐり", image: IMAGE)

    assert_select "main > form:first-of-type[action=?][method=post]", read_later_path do
      assert_select "button", "あとで読む"
      assert_select "input[type=hidden][name='subject[url]'][value=?]", CLEAN
      assert_select "input[type=hidden][name='subject[title]'][value=?]", "架空の町の喫茶店めぐり"
      assert_select "input[type=hidden][name='subject[image_url]'][value=?]", IMAGE
    end
  end

  test "種類の選択で記事を選んだときも、追跡パラメータを落とした URL をフォームに渡す" do
    get capture_path(url: PAGE, title: "架空の町の喫茶店めぐり")
    assert_select ".kind-choice a[href=?]", new_article_path(subject: { title: "架空の町の喫茶店めぐり", url: CLEAN })
  end

  test "ページ自体が別の種類と分かれば、今までどおりフォームへ飛ぶのでボタンは出ない" do
    get capture_path(url: "https://www.youtube.com/watch?v=aaaaaaaaaaa", title: "架空の動画 - YouTube")
    assert_redirected_to %r{/videos/new}
  end

  test "押すと記事を今日の「あとで読む」で記録し、記事の詳細ページで「あとで読むに入れた」と知らせる" do
    travel_to Time.utc(2026, 12, 7, 16, 0) do # 日本時間 12/8 1:00
      with_remote_image do
        assert_difference [ "Subject.count", "Event.count" ], 1 do
          tap_read_later
        end
      end
    end

    article = Subject.last
    assert_redirected_to article
    assert_equal [ "article", "架空の町の喫茶店めぐり", "news.example.com", CLEAN ],
                 [ article.kind, article.title, article.creator, article.external_ids["url"] ]
    event = article.events.sole
    assert_equal [ "wished", "2026-12-08", nil ], [ event.type, event.occurred_on, event.source_url ]
    assert article.cover.attached?

    follow_redirect!
    assert_select ".notice", "あとで読むに入れた"
    assert_select ".type-wished", "あとで読む"
  end

  test "同じ URL の記事があれば作らず、その記事へ飛ぶ (追跡パラメータ違いも同じ記事)" do
    tap_read_later(image_url: nil)
    article = Subject.last

    assert_no_difference [ "Subject.count", "Event.count" ] do
      tap_read_later(url: "#{CLEAN}?utm_source=x", image_url: nil)
    end
    assert_redirected_to article
    follow_redirect!
    assert_select ".notice", "もう記録してある"
  end

  test "画像が取れなくても記録はでき、取れなかったことだけ知らせる" do
    tap_read_later(image_url: "http://127.0.0.1/a.png")

    follow_redirect!
    assert_select ".notice", "あとで読むに入れた。画像は取得できなかった。"
    assert_not Subject.last.cover.attached?
  end

  test "タイトルが無ければ URL を名前にする" do
    tap_read_later(title: "", image_url: nil)
    assert_equal CLEAN, Subject.last.title
  end

  test "ナビの「あとで読む」で、あとで読むの記事が「読んだ」「やめた」のボタン付きで並ぶ" do
    wished = Subject.create!(kind: "article", title: "架空の記事")
    Event.create!(subject: wished, type: "wished", occurred_on: "2026-12-01")
    done = Subject.create!(kind: "article", title: "読み終えた架空の記事")
    Event.create!(subject: done, type: "wished", occurred_on: "2026-11-01")
    Event.create!(subject: done, type: "did", occurred_on: "2026-11-02")

    get root_path
    assert_select "header nav a[href=?]", read_later_path, text: "あとで読む"

    get read_later_path
    assert_response :success
    assert_select "h2", "あとで読む"
    assert_select "li.event", 1
    assert_select "li.event a[href=?]", subject_path(wished), text: "架空の記事"
    assert_select "li.event form[action=?] button", subject_transition_path(wished), text: "読んだ"
    assert_select "li.event form[action=?] button", subject_transition_path(wished), text: "やめた"
  end

  test "今日の候補の絞り込みに記事は出ず、時系列には出る" do
    get wishlist_path
    assert_select ".filters a", text: "記事", count: 0

    get root_path
    assert_select ".filters a[href=?]", root_path(kind: "article"), text: "記事"
  end

  test "http(s) でない URL は記録しない" do
    assert_no_difference "Subject.count" do
      tap_read_later(url: "javascript:alert(1)", image_url: nil)
    end
    assert_redirected_to root_path
  end
end
