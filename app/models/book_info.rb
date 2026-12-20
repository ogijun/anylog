require "resolv"

# ISBN から本の書名と著者を引く。問い合わせ先は openBD (鍵不要)。
# 接続の守りは SafeHttp。問い合わせるのは決めた1つのホストだけで、ISBN の形をしたものしか送らない。
#
# 国立国会図書館サーチの OpenSearch も鍵不要で引けるが、応答に 6〜15 秒かかることが多く、
# フォームを開くたびに待たせられないので使わない (openBD は数十ミリ秒)。
# 書影は取らない。openBD の書影 (summary.cover) はほぼ空で、国立国会図書館サーチの書影は
# 直リンクを Referer で拒否している (サーバから取るには Referer を偽るしかない)。
#
# 見つからない・つながらないときは nil。フォームを埋める補助なので、失敗で画面を止めない。
module BookInfo
  ENDPOINT = "https://api.openbd.jp/v1/get".freeze
  ISBN = /\A(?:97[89]\d{10}|\d{9}[\dX])\z/
  MAX_BYTES = 1.megabyte
  TIMEOUT = 3 # 秒 (フォームを開くのを待たせるので短く)

  Found = Data.define(:title, :creator)

  module_function

  # ハイフンと空白を除き、末尾の x を大文字にする。ISBN の形でなければ nil。
  def normalize(isbn)
    digits = isbn.to_s.gsub(/[\s-]/, "").upcase
    digits if ISBN.match?(digits)
  end

  def lookup(isbn, resolver: SafeHttp.method(:resolve), http: method(:get), deadline: TIMEOUT)
    isbn = normalize(isbn) or return

    uri = URI("#{ENDPOINT}?#{URI.encode_www_form(isbn:)}")
    # SafeHttp のタイムアウトは名前解決・接続・読み込みに別々にかかるので、全体にも締切を置く。
    Timeout.timeout(deadline) { parse(http.call(uri, SafeHttp.public_address(uri.host, resolver))) }
  rescue StandardError => e
    Rails.logger.info("BookInfo could not look up #{isbn}: #{e.class}: #{e.message}")
    nil
  end

  # openBD の応答は ISBN ごとの配列で、見つからなければ null。
  # 著者は ONIX の Contributor (1人ずつ) を使い、無ければ summary.author (表記はまちまち) をそのまま使う。
  def parse(json)
    book = JSON.parse(json).first or return
    title = book.dig("summary", "title").presence or return

    people = Array(book.dig("onix", "DescriptiveDetail", "Contributor")).filter_map { it.dig("PersonName", "content").presence }
    creator = people.any? ? people.map { person(it) }.join("、") : book.dig("summary", "author").presence
    Found.new(title:, creator:)
  end

  # 「谷崎, 潤一郎」→「谷崎潤一郎」、「永井, 荷風, 1879-1959」→「永井荷風」、
  # 「Townsend, Jessica, 1985-」→「Jessica Townsend」。区切りの無い名前はそのまま。
  def person(name)
    parts = name.split(/\s*,\s*/).grep_v(/\A\d*-\d*\z/)
    parts.all? { it.match?(/\A[^\x00-\x7F]+\z/) } ? parts.join : parts.reverse.join(" ")
  end

  def get(uri, ip) = SafeHttp.get(uri, ip, timeout: TIMEOUT) { read_limited(it) }

  def read_limited(response)
    raise SafeHttp::Refused, "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    body = +""
    response.read_body do |chunk|
      body << chunk
      raise SafeHttp::Refused, "#{MAX_BYTES} バイトを超えた" if body.bytesize > MAX_BYTES
    end
    body.force_encoding(Encoding::UTF_8)
  end
end
