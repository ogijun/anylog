# anylog

本・映画・料理・店 (外食)・動画を同一のデータモデルで記録し、体験どうしの相互参照を辿る個人用ライフログ。

設計とその理由は [DESIGN.md](DESIGN.md)。

## 動かす

```sh
bin/setup            # bundle install + db:prepare
bin/rails db:seed    # 連鎖の実例が入る (任意)
bin/rails server
```

## 構成

| 場所 | 役割 |
| --- | --- |
| `db/migrate/` | `subjects` / `events` の2テーブルと `current_state` ビュー |
| `app/models/subject.rb` `event.rb` | 記録の対象と、遷移イベント (種別は追記のみ、日付は精度可変) |
| `app/models/current_state.rb` | ビューの読み取り専用モデル。「最新イベントが現在の状態」 |
| `app/models/recorder.rb` `timeline.rb` `wishlist.rb` | 状態を持たないクエリ層 |
| `app/controllers/{books,films,dishes,places,videos}_controller.rb` | 種類ごとの入力。**意図的なコピー**、統合しない |

## デプロイ

kamal で VPS に置く。設定のひな形は `config/deploy.sample.yml` と `.kamal/secrets.sample`。
実際の値は gitignore した `config/deploy.yml` と `.kamal/secrets` にだけ書く (public リポジトリのため)。

鍵は Rails credentials に置き、コンテナには `RAILS_MASTER_KEY` だけを渡す。credentials には次が要る。
無いと production は起動しない。

```yaml
r2:
  endpoint: https://<アカウント ID>.r2.cloudflarestorage.com
  access_key_id: ...
  secret_access_key: ...
  bucket: ...          # 画像 (Active Storage)
  backup_bucket: ...   # SQLite のバックアップ (litestream)
```

初回:

```sh
bin/kamal setup                     # 以後は bin/kamal deploy
bin/kamal app exec --interactive "bin/rails runner 'User.create!(email_address: \"...\", password: \"...\")'"
```

ユーザーは1人だけ (DESIGN.md「認証」)。SQLite は litestream が R2 に流し続ける (Puma の plugin)。

### 復元

バックアップから別のファイルに戻して中身を確かめる (本番の DB には触れない):

```sh
bin/kamal app exec "bin/rails litestream:restore -- --database=storage/production.sqlite3 -o=/tmp/restored.sqlite3"
bin/kamal app exec "sqlite3 /tmp/restored.sqlite3 'select count(*) from events'"
```

本当に戻すときは、アプリを止めてから `-o` を付けずに復元し、起動し直す。

## テスト

```sh
bin/rails test
bin/rubocop
```
