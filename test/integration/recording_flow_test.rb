require "test_helper"

class RecordingFlowTest < ActionDispatch::IntegrationTest
  test "6種類それぞれのフォームが独立して開き、ナビから辿れる" do
    { new_book_path => "本を記録する", new_film_path => "映画を記録する", new_dish_path => "料理を記録する",
      new_place_path => "店を記録する", new_video_path => "動画を記録する", new_article_path => "記事を記録する" }.each do |path, heading|
      get path
      assert_response :success
      assert_select "h2", heading
      assert_select "header nav a[href=?]", path
    end
  end

  test "記事のフォームはタイトル・媒体・URL で、記録すると記事として詳細に飛ぶ" do
    get new_article_path
    assert_select "label", text: /媒体/
    assert_select "input[name='subject[url]']"

    assert_difference [ "Subject.count", "Event.count" ], 1 do
      post articles_path, params: {
        subject: { title: "架空の町の喫茶店めぐり", creator: "架空タイムズ", url: "https://news.example.com/a/1" },
        event: { type: "wished", occurred_on: "2026/1/1" }
      }
    end

    article = Subject.last
    assert_redirected_to article
    assert_equal [ "article", "架空タイムズ", "https://news.example.com/a/1" ],
                 [ article.kind, article.creator, article.external_ids["url"] ]
    follow_redirect!
    assert_select ".type-wished", "あとで読む"
  end

  test "店のフォームにだけ緯度経度がある" do
    get new_place_path
    assert_select "input[name='subject[lat]']"

    get new_book_path
    assert_select "input[name='subject[lat]']", false
    assert_select "input[name='subject[isbn]']"
  end

  test "本を記録すると subject と event ができ詳細に飛ぶ" do
    assert_difference [ "Subject.count", "Event.count" ], 1 do
      post books_path, params: {
        subject: { title: "細雪", creator: "谷崎潤一郎", isbn: "9784101005058" },
        event: { type: "wished", occurred_on: "2026/1/1", note: "映画の前に" }
      }
    end

    subject = Subject.last
    assert_redirected_to subject
    assert_equal "9784101005058", subject.external_ids["isbn"]

    follow_redirect!
    assert_select "h2", /細雪/
    assert_select ".type-wished"
  end

  test "タイトルが空なら 422 でフォームに戻る" do
    assert_no_difference "Subject.count" do
      post books_path, params: { subject: { title: "" }, event: { type: "wished", occurred_on: "2026/1/1" } }
    end
    assert_response :unprocessable_entity
    assert_select ".errors"
  end

  test "詳細ページには状態のボタンのほかに記録フォームを置かない" do
    post books_path, params: { subject: { title: "細雪" }, event: { type: "wished", occurred_on: "2026/1/1" } }
    subject = Subject.last

    get subject_path(subject)
    assert_select "form.record", 0
    assert_select ".state form[action=?]", subject_transition_path(subject)
  end

  test "caused_by で連鎖が辿れる" do
    post books_path, params: { subject: { title: "細雪" }, event: { type: "did", occurred_on: "2026/1/1" } }
    read = Subject.find_by!(title: "細雪").events.sole

    post films_path, params: {
      subject: { title: "細雪 (1983)", creator: "市川崑" },
      event: { type: "wished", occurred_on: "2026/1/5", caused_by: read.id }
    }

    assert_equal read, Subject.find_by!(title: "細雪 (1983)").events.sole.cause
    get root_path
    assert_select ".cause", /細雪 から/
  end
end

class ListingTest < ActionDispatch::IntegrationTest
  test "時系列は kind をまたいで一本に並び kind で絞れる" do
    post books_path, params: { subject: { title: "細雪" }, event: { type: "did", occurred_on: "2026/1/1" } }
    post places_path, params: { subject: { title: "芦屋の割烹" }, event: { type: "did", occurred_on: "2026/5/1" } }

    get root_path
    assert_response :success
    assert_select ".event", 2

    get root_path(kind: "book")
    assert_select ".event", 1
    assert_select ".event", /細雪/
  end

  test "今日の候補には wished だけが出る" do
    post books_path, params: { subject: { title: "したい本" }, event: { type: "wished", occurred_on: "2026/1/1" } }
    post films_path, params: { subject: { title: "観た映画" }, event: { type: "did", occurred_on: "2026/1/1" } }

    get wishlist_path
    assert_response :success
    assert_select ".event", 1
    assert_select ".event", /したい本/
  end
end
