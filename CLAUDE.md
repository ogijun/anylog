# anylog

本・映画・料理・店 (外食)・動画・記事を同一のデータモデルで記録する個人用ライフログ。
Rails 8.1 / Hotwire (importmap) / SQLite。

**設計判断とその理由はすべて [DESIGN.md](DESIGN.md) にある。実装を変える前に読むこと。**

## このリポジトリ固有の規約

- **削減の優先順位は 状態 > 結合 > 複雑性 > コード量。** 対立したらこの順で決める。
- **`app/controllers/{books,films,dishes,places,videos,articles}_controller.rb` と対応するフォームは意図的な重複。**
  「共通化できる」と見えるが、統一フォームは「今どの種類か」という状態を持つ。**統合しない。**
  6つ全部に同じ変更を入れるのが正しい対応。
- **種類ごとの文言は `ApplicationHelper` の表 (`KIND_LABELS` / `VERB_LABELS` / `TRANSITION_LABELS`) に置く。**
  `if kind == "article"` のような分岐を散らさない。
- **`events.type` は追記のみ。** モデルで拒否している。
  状態を変えたいときは UPDATE ではなくイベントを追記する。`occurred_on` / `rating` / `note` / `title` は普通に UPDATE してよい。
- **`events.occurred_on` は精度可変の文字列** (`"2026"` / `"2026-03"` / `"2026-03-05"` / `"2026-03-05T14:30"` / `NULL` = 不明)。
  Date として扱わず gem の `FuzzyTimestamp` (ogijun/fuzzy_timestamp) を通す。`parse` には `now: Time.current` を渡す。同じ日付どうしは `created_at` で並べる (`id` はランダム)。
- **現在の状態は `current_state` ビューから読む。** `events` を直接畳んで status を計算しない。
- **`events.type` は STI の予約カラム名だが `inheritance_column = nil` で無効化済み。** リネームしない。
- **画面は全部ログインが要る (一人用)。** 開けるのは `allow_unauthenticated_access` を書いたものだけ。
  結合テストは `test_helper` の setup で既定でログインしてから始まる。マルチユーザーにはしない (DESIGN.md「認証」)。
- **`schema_format = :sql`。** ビューを保持するため。migration 後は `db/structure.sql` をコミットする。
  `structure.sql` に残る `/*application='Lifelog'*/` は旧名で作ったときの SQL が `sqlite_master` にそのまま残っているもの。手で書き換えても次の dump で戻るので触らない。

## コマンド

```sh
bin/rails test      # 272件, 1秒未満
bin/rubocop
bin/rails db:reset  # 再作成 + seed (連鎖の実例が入る)
bin/rails server
```

## 注意

- **public リポジトリ。** 運用で溜まった実データを seed / fixture / テストに入れないこと。
  デプロイ先の値 (`config/deploy.yml` / `.kamal/secrets`) は gitignore 済み。コミットするのはひな形 (`*.sample*`) だけ。手順は README「デプロイ」。
- 外部 API は ISBN から書名と著者を引く `BookInfo` (openBD) だけ。取ったものを残すときは `subjects.external_ids` (JSON) に格納する。
- **外部への接続は `SafeHttp` を通す。** SSRF 対策 (内部アドレスの拒否、解決した IP への直接接続、
  プロキシを使わない、タイムアウト) が入っている。使っているのは `RemoteImage` (画像の取り込み)、`BookInfo` (openBD に ISBN を問い合わせるだけ)、
  `ShortLink` (決めた短縮 URL のホストの Location を読むだけ) だけ。別の経路で `Net::HTTP` や `open-uri` を使わない。
- 画像 (`Subject#cover`) は Active Storage の抽象だけを使う。ローカルのファイルパスに依存しない。
  保存先は開発・テストがローカルのディスク、production が Cloudflare R2 (`config/storage.yml` の `r2`、鍵は credentials)。
  production は R2 の鍵が無いと起動しない (黙ってローカルに保存しないため)。
