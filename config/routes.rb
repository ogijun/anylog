Rails.application.routes.draw do
  root "timeline#index"

  # 一人用のログイン。新規登録とパスワードの再設定は無い (DESIGN.md「認証」)。
  resource :session, only: [ :new, :create, :destroy ]

  resource :wishlist, only: :show

  # 入力フォームは種類ごとに分ける。統一フォームは「今どの種類か」という状態を持つため。
  resources :books, only: [ :new, :create ]
  resources :films, only: [ :new, :create ]
  resources :dishes, only: [ :new, :create ]
  resources :places, only: [ :new, :create ]
  resources :videos, only: [ :new, :create ]
  resources :articles, only: [ :new, :create ]
  resource :bookmarklet, only: :show
  # 日付の欄の入力中に、読み取った結果を返す (読み取りの規則はサーバの FuzzyTimestamp.parse だけに置く)。
  get "fuzzy_date", to: "fuzzy_dates#show", as: :fuzzy_date
  resource :capture, only: :show
  # 記事の「あとで読む」の一覧と、capture の画面からの一押し。
  resource :read_later, only: [ :show, :create ]

  resources :subjects, only: :show do
    resource :cover, only: [ :update, :destroy ]
    resource :transition, only: :create
  end
  resources :events, only: [ :edit, :update, :destroy ]

  get "up" => "rails/health#show", as: :rails_health_check
  # ホーム画面に追加したときの名前・アイコン・表示 (アドレスバー無し)。
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
end
