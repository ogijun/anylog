require "test_helper"

class BookInfoTest < ActiveSupport::TestCase
  PUBLIC_IP = "104.21.1.1"

  # openBD の応答の形 (必要なところだけ)。見つからない ISBN は null になる。
  def book(title:, contributors: [], author: "")
    { "onix" => { "DescriptiveDetail" => { "Contributor" => contributors.map { { "PersonName" => { "content" => it } } } } },
      "summary" => { "title" => title, "author" => author, "cover" => "" } }
  end

  def resolver(*ips) = ->(_host) { ips }

  # 本物の通信の代わり。問い合わせ先を覚えておき、決まった本文を返す。
  def lookup(isbn, body: [ book(title: "細雪", contributors: [ "谷崎, 潤一郎" ]) ].to_json, ips: [ PUBLIC_IP ])
    calls = []
    fake = ->(uri, ip) { calls << [ uri.to_s, ip ]; body }
    [ BookInfo.lookup(isbn, resolver: resolver(*ips), http: fake), calls ]
  end

  test "ISBN で openBD に問い合わせ、書名と著者を返す" do
    found, calls = lookup("9784101005058")

    assert_equal BookInfo::Found.new(title: "細雪", creator: "谷崎潤一郎"), found
    assert_equal [ [ "https://api.openbd.jp/v1/get?isbn=9784101005058", PUBLIC_IP ] ], calls
  end

  test "ハイフンや空白の入った ISBN、ISBN-10 も受け付ける" do
    _, calls = lookup(" 978-4-10-100505-8 ")
    assert_equal "https://api.openbd.jp/v1/get?isbn=9784101005058", calls.sole.first

    _, calls = lookup("4-04-102209-x")
    assert_equal "https://api.openbd.jp/v1/get?isbn=404102209X", calls.sole.first
  end

  test "ISBN の形でなければ問い合わせない" do
    [ "", nil, "abc", "12345", "9784101005058,9784041022092", "97841010050581" ].each do |isbn|
      found, calls = lookup(isbn)
      assert_nil found, isbn.inspect
      assert_empty calls, isbn.inspect
    end
  end

  test "著者の表記を直す: 日本語の「姓, 名」はつなげ、生没年は落とし、欧文は「名 姓」にする" do
    body = [ book(title: "ネバームーア. 2", contributors: [ "Townsend, Jessica, 1985-", "田辺, 千幸" ]) ].to_json
    assert_equal "Jessica Townsend、田辺千幸", lookup("9784152099778", body:).first.creator

    body = [ book(title: "濹東綺譚", contributors: [ "永井, 荷風, 1879-1959" ]) ].to_json
    assert_equal "永井荷風", lookup("9784041022092", body:).first.creator

    body = [ book(title: "いい子は家で", contributors: [ "青木 淳悟" ]) ].to_json
    assert_equal "青木 淳悟", lookup("9784087605013", body:).first.creator
  end

  test "著者の一覧が無ければ summary の著者をそのまま使い、それも無ければ nil" do
    body = [ book(title: "細雪", author: "谷崎潤一郎／著") ].to_json
    assert_equal "谷崎潤一郎／著", lookup("9784101005058", body:).first.creator

    body = [ book(title: "細雪") ].to_json
    assert_nil lookup("9784101005058", body:).first.creator
  end

  test "見つからなければ nil" do
    assert_nil lookup("9784101005058", body: "[null]").first
    assert_nil lookup("9784101005058", body: [ book(title: "") ].to_json).first
  end

  test "つながらない・壊れた応答では nil を返し、フォームを止めない" do
    assert_nil lookup("9784101005058", ips: [ "127.0.0.1" ]).first
    assert_nil lookup("9784101005058", body: "<html>メンテナンス中").first
    assert_nil lookup("9784101005058", body: "{}").first

    slow = ->(*) { sleep 1 }
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    assert_nil BookInfo.lookup("9784101005058", resolver: resolver(PUBLIC_IP), http: slow, deadline: 0.1)
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 0.5

    refused = ->(*) { raise SafeHttp::Refused, "HTTP 503" }
    assert_nil BookInfo.lookup("9784101005058", resolver: resolver(PUBLIC_IP), http: refused)
  end
end
