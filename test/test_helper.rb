ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

# 画面は全部ログインが要る。結合テストは既定でただ1人のユーザーとしてログインしてから始める。
# ログインそのものを確かめるテスト (authentication_test.rb) は setup でログアウトする。
OWNER_EMAIL = "owner@example.com".freeze
OWNER_PASSWORD = "a-long-password".freeze

class ActionDispatch::IntegrationTest
  setup do
    User.create!(email_address: OWNER_EMAIL, password: OWNER_PASSWORD)
    post session_path, params: { email_address: OWNER_EMAIL, password: OWNER_PASSWORD }
  end
end
