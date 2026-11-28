# frozen_string_literal: true

require "test_helper"

class StockTest < Minitest::Test
  include TestHelpers

  def test_stores_ticker_and_exact_price
    stock = stock("META", 0.1)
    assert_equal "META", stock.ticker
    assert_equal Rational(1, 10), stock.current_price
  end

  def test_ticker_is_copied_and_frozen
    name = +"META"
    stock = stock(name, 1)
    name << "X"
    assert_equal "META", stock.ticker
    assert_predicate stock.ticker, :frozen?
  end

  def test_update_price
    stock = stock("META", 100)
    stock.update_price(Rational(250, 3))
    assert_equal Rational(250, 3), stock.current_price
  end

  def test_invalid_tickers
    ["", nil, :META, 1].each do |ticker|
      error = assert_raises(Error) { Stock.new(ticker, 1) }
      assert_match(/ticker must be a non-empty String/, error.message)
    end
  end

  def test_invalid_prices
    { nil => /must be an Integer/, "10" => /must be an Integer/, Float::INFINITY => /finite/,
      Float::NAN => /finite/, 0 => /greater than 0/, -5 => /greater than 0/ }.each do |price, message|
      error = assert_raises(Error) { Stock.new("META", price) }
      assert_match(/META price/, error.message)
      assert_match(message, error.message)
    end
  end

  def test_failed_update_keeps_previous_price
    stock = stock("META", 100)
    assert_raises(Error) { stock.update_price(-1) }
    assert_equal 100, stock.current_price
  end

  def test_error_is_distinguishable_from_ruby_argument_errors
    assert_operator Error, :<, ArgumentError
    error = assert_raises(ArgumentError) { Portfolio.new(stocks: [], holdings: {}) }
    refute_kind_of Error, error
  end

  def test_unsupported_number_error_mentions_bigdecimal_hint
    error = assert_raises(Error) { Stock.new("META", Object.new) }
    assert_match(/\.to_r/, error.message)
  end
end
