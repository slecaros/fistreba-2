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
    assert_empty p.rebalance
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

  def test_task_example_forty_sixty
    p = portfolio([meta, aapl], holdings: { "META" => 10, "AAPL" => 0 },
                                allocation: { "META" => 0.4, "AAPL" => 0.6 })
    assert_equal [trade("META", :sell, 6, 100), trade("AAPL", :buy, 12, 50)], p.rebalance
  end

  def test_balanced_portfolio_needs_no_trades
    p = portfolio([meta, aapl], holdings: { "META" => 4, "AAPL" => 12 },
                                allocation: { "META" => 0.4, "AAPL" => 0.6 })
    assert_empty p.rebalance
  end

  def test_allocated_but_not_held_stock_is_bought
    p = portfolio([meta, aapl], holdings: { "META" => 5 }, allocation: { "META" => 0.5, "AAPL" => 0.5 })
    assert_equal [trade("META", :sell, 2.5, 100), trade("AAPL", :buy, 5, 50)], p.rebalance
  end

  def test_single_stock_at_full_allocation
    assert_empty portfolio([meta], holdings: { "META" => 3 }, allocation: { "META" => 1 }).rebalance
  end

  def test_stock_neither_held_nor_allocated_produces_no_trade
    p = portfolio([meta, aapl], holdings: { "META" => 1 }, allocation: { "META" => 1 })
    assert_empty p.rebalance
  end

  def test_sells_come_before_buys_and_each_group_is_sorted
    stocks = [stock("D", 10), stock("B", 10), stock("A", 10), stock("C", 10)]
    p = portfolio(stocks, holdings: { "A" => 10, "B" => 10, "C" => 0, "D" => 0 },
                          allocation: { "A" => 0, "B" => 0, "C" => 0.5, "D" => 0.5 })
    assert_equal [trade("A", :sell, 10, 10), trade("B", :sell, 10, 10),
                  trade("C", :buy, 10, 10), trade("D", :buy, 10, 10)], p.rebalance
  end

  def test_unallocated_holding_is_sold_in_full
    p = portfolio([meta, aapl], holdings: { "META" => 3, "AAPL" => 2 }, allocation: { "META" => 1 })
    assert_equal [trade("AAPL", :sell, 2, 50), trade("META", :buy, 1, 100)], p.rebalance
  end
end
