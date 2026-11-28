# frozen_string_literal: true

module PortfolioRebalancer
  class Portfolio
    def initialize(stocks:, holdings:, allocation:)
      @stocks = validate_stocks(stocks)
      @holdings = holdings
      @allocation = allocation
    end

    private

    def validate_stocks(stocks)
      raise Error, "stocks must be a non-empty Array of Stock" unless stocks.is_a?(Array) && !stocks.empty?
      raise Error, "stocks must contain only Stock objects" unless stocks.all?(Stock)

      tickers = stocks.map(&:ticker)
      duplicates = tickers.select { |ticker| tickers.count(ticker) > 1 }.uniq
      raise Error, "stocks has duplicate tickers: #{duplicates.join(', ')}" unless duplicates.empty?

      stocks.dup.freeze
    end
  end
end
