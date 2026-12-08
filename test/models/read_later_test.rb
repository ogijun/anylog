require "test_helper"

class ReadLaterTest < ActiveSupport::TestCase
  test "記事の URL から utm_* と # 以降を落とし、ほかのパラメータは順も書き方もそのまま残す" do
    assert_equal "https://news.example.com/a/1",
                 ReadLater.clean_url("https://news.example.com/a/1?utm_source=x&utm_medium=social#comments")
    assert_equal "https://news.example.com/a?id=1&page=2&flag",
                 ReadLater.clean_url("https://news.example.com/a?id=1&utm_campaign=c&page=2&flag#top")
    assert_equal "https://news.example.com/a?q=%E8%A8%98%E4%BA%8B",
                 ReadLater.clean_url("https://news.example.com/a?q=%E8%A8%98%E4%BA%8B")
  end

  test "同じ URL の記事を探す。別の種類や別の URL は同じ記事にしない" do
    url = "https://news.example.com/a/1"
    article = Subject.create!(kind: "article", title: "架空の記事", external_ids: { "url" => url })
    Subject.create!(kind: "video", title: "架空の動画", external_ids: { "url" => "https://news.example.com/v/1" })

    assert_equal article, ReadLater.find(url)
    assert_nil ReadLater.find("https://news.example.com/v/1")
    assert_nil ReadLater.find("https://news.example.com/a/2")
  end
end
