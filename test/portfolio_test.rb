# frozen_string_literal: true

require "test_helper"

class PortfolioTest < Minitest::Test
  include TestHelpers

  def meta = @meta ||= stock("META", 100)
  def aapl = @aapl ||= stock("AAPL", 50)

  def test_invalid_portfolios
    one = { "META" => 1 }
    {
      /duplicate tickers: META/ => -> { portfolio([meta, stock("META", 1)], allocation: one) },
      /non-empty Array/ => -> { portfolio([], allocation: {}) },
      /only Stock objects/ => -> { portfolio([meta, "AAPL"], allocation: one) }
    }.each do |message, build|
      error = assert_raises(Error, message.inspect, &build)
      assert_match message, error.message
    end
  end
end
