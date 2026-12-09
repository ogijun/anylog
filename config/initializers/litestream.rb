# SQLite のバックアップ先 (R2)。鍵は画像と同じ credentials の r2: に置く (config/storage.yml):
#   r2:
#     endpoint: https://<アカウント ID>.r2.cloudflarestorage.com
#     access_key_id: ...
#     secret_access_key: ...
#     bucket: ...          # 画像
#     backup_bucket: ...   # SQLite のバックアップ
# litestream は production の Puma の plugin として動く (config/puma.rb)。
if (r2 = Rails.application.credentials.r2)
  Litestream.replica_bucket = r2[:backup_bucket]
  Litestream.replica_endpoint = r2[:endpoint]
  Litestream.replica_region = "auto"
  Litestream.replica_key_id = r2[:access_key_id]
  Litestream.replica_access_key = r2[:secret_access_key]
end
