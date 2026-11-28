# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "portfolio_rebalancer"

meta = PortfolioRebalancer::Stock.new("META", 500)
aapl = PortfolioRebalancer::Stock.new("AAPL", 200)

portfolio = PortfolioRebalancer::Portfolio.new(
  stocks: [meta, aapl],
  holdings: { "META" => 10 },
  allocation: { "META" => 0.4, "AAPL" => 0.6 }
)

puts "Before: META #{format('%.1f%%', portfolio.current_weights['META'] * 100)}"
puts portfolio.rebalance

# Prices are live: a new last price changes the next rebalance.
aapl.update_price(250)
puts "\nAfter AAPL moves to 250:"
puts portfolio.rebalance
