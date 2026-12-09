# 外 (iPhone) から記録するために公開するので、一人用のログインを入れる。
# マルチユーザーにはしない (users に持ち主の列を足さない)。DESIGN.md「認証」を参照。
class CreateUsersAndSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.timestamps
    end
    add_index :users, :email_address, unique: true

    create_table :sessions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end
  end
end
