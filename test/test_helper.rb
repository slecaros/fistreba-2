# frozen_string_literal: true

require "minitest/autorun"
require "portfolio_rebalancer"

module TestHelpers
  include PortfolioRebalancer

  def stock(ticker, price) = Stock.new(ticker, price)
end
