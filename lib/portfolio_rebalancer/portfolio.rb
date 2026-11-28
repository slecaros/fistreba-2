# frozen_string_literal: true

module PortfolioRebalancer
  # A set of stocks, the shares held of each, and the target allocation.
  #
  # The stocks are kept by reference so prices stay live: Stock#update_price
  # affects the next call. Holdings and allocation are frozen copies.
  class Portfolio
    # @param stocks [Array<Stock>] unique tickers; the only source of prices
    # @param holdings [Hash{String => Numeric}] shares per ticker (>= 0);
    #   a stock that is absent holds 0 shares
    # @param allocation [Hash{String => Numeric}] target weight per ticker as
    #   a fraction (0.4 for 40%); must sum to exactly 1. A stock that is
    #   absent has a target of 0.
    # @raise [Error] if any input is invalid
    def initialize(stocks:, holdings:, allocation:)
      @stocks = validate_stocks(stocks)
      tickers = @stocks.map(&:ticker)
      @holdings = validate_map("holdings", holdings, tickers)
      @allocation = validate_map("allocation", allocation, tickers)
      validate_weights_sum
    end

    # Trades that bring the portfolio to its allocation, sells first.
    #
    # The target value of each stock is total * weight. Because the weights
    # sum to 1 and the arithmetic is exact, three invariants follow:
    # buys cost exactly what sells raise, applying the trades yields the
    # allocation exactly (so a second rebalance returns []), and a holding
    # without allocation is sold in full.
    #
    # Sells come first because they fund the buys. This portfolio is not
    # modified.
    #
    # @return [Array<Trade>] sells then buys, each group sorted by ticker
    def rebalance
      prices = price_snapshot
      total = value_of(prices)

      trades = @stocks.filter_map do |stock|
        price = prices.fetch(stock.ticker)
        delta = total * @allocation.fetch(stock.ticker, 0) - shares_of(stock.ticker) * price
        next if delta.zero?

        Trade.new(ticker: stock.ticker, action: delta.positive? ? :buy : :sell,
                  shares: delta.abs / price, price: price)
      end

      trades.sort_by { |trade| [trade.action == :sell ? 0 : 1, trade.ticker] }
    end

    # @return [Rational] market value of all holdings
    def total_value = value_of(price_snapshot)

    # @return [Hash{String => Rational}] share of total value per stock, or
    #   {} when the portfolio is worth nothing
    def current_weights
      prices = price_snapshot
      total = value_of(prices)
      return {} if total.zero?

      prices.to_h { |ticker, price| [ticker, shares_of(ticker) * price / total] }
    end

    private

    def shares_of(ticker) = @holdings.fetch(ticker, 0)

    def value_of(prices)
      @holdings.sum(Rational(0)) { |ticker, shares| shares * prices.fetch(ticker) }
    end

    # One price per ticker, read once so every trade in a call uses the same
    # prices. Reads and checks every stock in `stocks`, including ones that
    # are neither held nor allocated. The check also covers subclasses that
    # override current_price: a Float would silently break exactness and a
    # price of 0 would divide by zero.
    def price_snapshot
      @stocks.to_h do |stock|
        price = PortfolioRebalancer.to_rational(stock.current_price, "#{stock.ticker} current_price")
        raise Error, "#{stock.ticker} current_price must be greater than 0, got #{price.to_f}" unless price.positive?

        [stock.ticker, price]
      end
    end

    def validate_stocks(stocks)
      raise Error, "stocks must be a non-empty Array of Stock" unless stocks.is_a?(Array) && !stocks.empty?
      raise Error, "stocks must contain only Stock objects" unless stocks.all?(Stock)

      tickers = stocks.map(&:ticker)
      duplicates = tickers.select { |ticker| tickers.count(ticker) > 1 }.uniq
      raise Error, "stocks has duplicate tickers: #{duplicates.join(', ')}" unless duplicates.empty?

      stocks.dup.freeze
    end

    # Returns a frozen copy with every value converted to a Rational >= 0.
    def validate_map(field, map, tickers)
      raise Error, "#{field} must be a Hash, got #{map.class}" unless map.is_a?(Hash)

      map.to_h do |ticker, value|
        raise Error, "#{field} key #{ticker.inspect} must be a String ticker present in stocks" unless tickers.include?(ticker)

        amount = PortfolioRebalancer.to_rational(value, "#{field} for #{ticker}")
        raise Error, "#{field} for #{ticker} must be >= 0, got #{amount.to_f}" if amount.negative?

        [ticker, amount]
      end.freeze
    end

    # Exact sum, so 0.4 + 0.6 passes and a typo such as 40/50 is rejected
    # rather than silently rescaled.
    def validate_weights_sum
      sum = @allocation.values.sum(Rational(0))
      return if sum == 1

      raise Error, "allocation weights must sum to 1, got #{sum} (off by #{(sum - 1).to_f}). " \
                   "Weights are fractions (0.4 for 40%); pass computed or repeating fractions as Rationals, e.g. Rational(1, 3)"
    end
  end
end
