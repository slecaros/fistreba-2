# frozen_string_literal: true

module PortfolioRebalancer
  class Portfolio
    def initialize(stocks:, holdings:, allocation:)
      @stocks = validate_stocks(stocks)
      tickers = @stocks.map(&:ticker)
      @holdings = validate_map("holdings", holdings, tickers)
      @allocation = validate_map("allocation", allocation, tickers)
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

    def validate_map(field, map, tickers)
      raise Error, "#{field} must be a Hash, got #{map.class}" unless map.is_a?(Hash)

      map.to_h do |ticker, value|
        raise Error, "#{field} key #{ticker.inspect} must be a String ticker present in stocks" unless tickers.include?(ticker)

        amount = PortfolioRebalancer.to_rational(value, "#{field} for #{ticker}")
        raise Error, "#{field} for #{ticker} must be >= 0, got #{amount.to_f}" if amount.negative?

        [ticker, amount]
      end.freeze
    end
  end
end
