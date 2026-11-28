# frozen_string_literal: true

require "minitest/autorun"
require "portfolio_rebalancer"

module TestHelpers
  include PortfolioRebalancer

  def stock(ticker, price) = Stock.new(ticker, price)

  def portfolio(stocks, holdings: {}, allocation:)
    Portfolio.new(stocks: stocks, holdings: holdings, allocation: allocation)
  end

  # Holdings after executing the trades, as a new holdings Hash.
  def apply(holdings, trades)
    trades.each_with_object(holdings.transform_values { |v| PortfolioRebalancer.to_rational(v, "holding") }) do |trade, result|
      sign = trade.action == :buy ? 1 : -1
      result[trade.ticker] = result.fetch(trade.ticker, 0) + sign * trade.shares
    end
  end
end
