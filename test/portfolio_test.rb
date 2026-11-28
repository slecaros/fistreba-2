# frozen_string_literal: true

require "test_helper"

class PortfolioTest < Minitest::Test
  include TestHelpers

  def meta = @meta ||= stock("META", 100)
  def aapl = @aapl ||= stock("AAPL", 50)

  def trade(ticker, action, shares, price)
    Trade.new(ticker: ticker, action: action, shares: shares.to_r, price: price.to_r)
  end

  def test_invalid_portfolios
    s = [meta, aapl]
    one = { "META" => 1 }
    {
      /holdings for META must be >= 0/ => -> { portfolio(s, holdings: { "META" => -1 }, allocation: one) },
      /allocation for META must be >= 0/ => -> { portfolio(s, allocation: { "META" => -1, "AAPL" => 2 }) },
      /must sum to 1, got 9\/10 / => -> { portfolio(s, allocation: { "META" => 0.4, "AAPL" => 0.5 }) },
      /0\.4 for 40%.*Rational\(1, 3\)/ => lambda {
        portfolio([meta, aapl, stock("X", 1)], allocation: { "META" => 1.0 / 3, "AAPL" => 1.0 / 3, "X" => 1.0 / 3 })
      },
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

  def test_current_weights_cover_every_stock
    p = portfolio([meta, aapl], holdings: { "META" => 1 }, allocation: { "META" => 1 })
    assert_equal({ "META" => 1, "AAPL" => 0 }, p.current_weights)
    assert_equal 100, p.total_value
  end

  def test_zero_value_portfolio
    p = portfolio([meta], allocation: { "META" => 1 })
    assert_equal({}, p.current_weights)
    assert_equal 0, p.total_value
  end

  def test_subclass_returning_a_float_is_coerced
    live = Class.new(Stock) { def current_price = 2.5 }.new("LIVE", 1)
    p = portfolio([live], holdings: { "LIVE" => 2 }, allocation: { "LIVE" => 1 })
    assert_equal 5, p.total_value
  end

  def test_trade_to_s_and_to_h
    t = trade("META", :sell, Rational(1, 3), Rational(201, 2))
    assert_equal "SELL META  0.333333 shares @ 100.50 = 33.50", t.to_s
    assert_equal({ ticker: "META", action: :sell, shares: Rational(1, 3), price: Rational(201, 2),
                   value: Rational(67, 2) }, t.to_h)
  end
end
