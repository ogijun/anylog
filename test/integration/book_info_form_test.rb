require "test_helper"

class BookInfoFormTest < ActionDispatch::IntegrationTest
  # 外部への問い合わせの代わり。渡された ISBN を覚えておき、決まった結果を返す。
  def stub_lookup(found)
    calls = []
    original = BookInfo.method(:lookup)
    BookInfo.define_singleton_method(:lookup) { |isbn, **| calls << isbn; found }
    yield calls
  ensure
    BookInfo.define_singleton_method(:lookup, original)
  end

  test "ISBN だけで本のフォームを開くと、書名と著者を埋める (保存はしない)" do
    stub_lookup(BookInfo::Found.new(title: "細雪 上巻", creator: "谷崎潤一郎")) do |calls|
      assert_no_difference "Subject.count" do
        get new_book_path(subject: { isbn: "9784101005058", url: "https://www.amazon.co.jp/dp/4101005052" })
      end

      assert_equal [ "9784101005058" ], calls
      assert_select "input[name='subject[title]'][value=?]", "細雪 上巻"
      assert_select "input[name='subject[creator]'][value=?]", "谷崎潤一郎"
      assert_select "input[name='subject[isbn]'][value=?]", "9784101005058"
      assert_select ".notice", /openBD/
    end
  end

  test "書名が分かっていれば問い合わせない" do
    stub_lookup(BookInfo::Found.new(title: "別の本", creator: "別の人")) do |calls|
      get new_book_path(subject: { title: "細雪", isbn: "9784101005058" })

      assert_empty calls
      assert_select "input[name='subject[title]'][value=?]", "細雪"
    end
  end

  test "著者が分かっていれば著者は上書きしない" do
    stub_lookup(BookInfo::Found.new(title: "細雪 上巻", creator: "谷崎潤一郎 著")) do
      get new_book_path(subject: { isbn: "9784101005058", creator: "谷崎 潤一郎" })

      assert_select "input[name='subject[title]'][value=?]", "細雪 上巻"
      assert_select "input[name='subject[creator]'][value=?]", "谷崎 潤一郎"
    end
  end

  test "見つからなければ空のまま、ISBN は残る" do
    stub_lookup(nil) do
      get new_book_path(subject: { isbn: "9784101005058" })

      assert_response :success
      assert_select "input[name='subject[title]']:not([value])"
      assert_select "input[name='subject[isbn]'][value=?]", "9784101005058"
      assert_select ".notice", false
    end
  end

  test "ISBN が無ければ問い合わせない" do
    stub_lookup(nil) do |calls|
      get new_book_path
      assert_empty calls
    end
  end
end
