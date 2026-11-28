# frozen_string_literal: true

require "test_helper"

class PortfolioTest < Minitest::Test
  include TestHelpers

  def meta = @meta ||= stock("META", 100)
  def aapl = @aapl ||= stock("AAPL", 50)

  def test_invalid_portfolios
    s = [meta, aapl]
    one = { "META" => 1 }
    {
      /holdings for META must be >= 0/ => -> { portfolio(s, holdings: { "META" => -1 }, allocation: one) },
      /allocation for META must be >= 0/ => -> { portfolio(s, allocation: { "META" => -1, "AAPL" => 2 }) },
      /holdings key "GOOG"/ => -> { portfolio(s, holdings: { "GOOG" => 1 }, allocation: one) },
      /allocation key "GOOG"/ => -> { portfolio(s, allocation: { "GOOG" => 1 }) },
      /holdings key :META/ => -> { portfolio(s, holdings: { META: 1 }, allocation: one) },
      /duplicate tickers: META/ => -> { portfolio([meta, stock("META", 1)], allocation: one) },
      /non-empty Array/ => -> { portfolio([], allocation: {}) },
      /only Stock objects/ => -> { portfolio([meta, "AAPL"], allocation: one) },
      /holdings for META must be an Integer/ => -> { portfolio(s, holdings: { "META" => "1" }, allocation: one) },
      /allocation for META must be an Integer/ => -> { portfolio(s, allocation: { "META" => nil }) },
      /holdings must be a Hash, got Array/ => -> { portfolio(s, holdings: [], allocation: one) },
      /allocation must be a Hash, got NilClass/ => -> { portfolio(s, allocation: nil) }
    }.each do |message, build|
      error = assert_raises(Error, message.inspect, &build)
      assert_match message, error.message
    end
  end
end
