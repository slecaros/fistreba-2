# frozen_string_literal: true

module PortfolioRebalancer
  class Portfolio
    def initialize(stocks:, holdings:, allocation:)
      @stocks = validate_stocks(stocks)
      tickers = @stocks.map(&:ticker)
      @holdings = validate_map("holdings", holdings, tickers)
      @allocation = validate_map("allocation", allocation, tickers)
      validate_weights_sum
    end

    def rebalance
      prices = price_snapshot
      total = value_of(prices)

      sells_first(@stocks.filter_map { |stock| trade_for(stock, prices, total) })
    end

    def total_value = value_of(price_snapshot)

    def current_weights
      prices = price_snapshot
      total = value_of(prices)
      return {} if total.zero?

      prices.to_h { |ticker, price| [ticker, shares_of(ticker) * price / total] }
    end

    private

    def shares_of(ticker) = @holdings.fetch(ticker, 0)

    def trade_for(stock, prices, total)
      price = prices.fetch(stock.ticker)
      delta = total * @allocation.fetch(stock.ticker, 0) - shares_of(stock.ticker) * price
      return if delta.zero?

      Trade.new(ticker: stock.ticker, action: delta.positive? ? :buy : :sell,
                shares: delta.abs / price, price: price)
    end

    def sells_first(trades)
      trades.sort_by { |trade| [trade.action == :sell ? 0 : 1, trade.ticker] }
    end

    def value_of(prices)
      @holdings.sum(Rational(0)) { |ticker, shares| shares * prices.fetch(ticker) }
    end

    def price_snapshot
      @stocks.to_h { |stock| [stock.ticker, validated_price(stock)] }
    end

    def validated_price(stock)
      price = PortfolioRebalancer.to_rational(stock.current_price, "#{stock.ticker} current_price")
      raise Error, "#{stock.ticker} current_price must be greater than 0, got #{price.to_f}" unless price.positive?

      price
    end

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

    def validate_weights_sum
      sum = @allocation.values.sum(Rational(0))
      raise Error, weights_sum_message(sum) unless sum == 1
    end

    def weights_sum_message(sum)
      "allocation weights must sum to 1, got #{sum} (off by #{(sum - 1).to_f}). " \
        "Weights are fractions (0.4 for 40%); pass computed or repeating fractions as Rationals, e.g. Rational(1, 3)"
    end
  end
end
