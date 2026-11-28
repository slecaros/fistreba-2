# frozen_string_literal: true

module PortfolioRebalancer
  # One order produced by Portfolio#rebalance.
  #
  # `shares` is a positive Rational and `price` the price used for the whole
  # rebalance. `value` is derived so it can never disagree with them.
  Trade = Data.define(:ticker, :action, :shares, :price) do
    # @return [Rational] shares * price
    def value = shares * price

    def to_h = super.merge(value: value)

    # Display only: format rounds, the Trade itself stays exact.
    def to_s
      format("%-4s %-5s %.6f shares @ %.2f = %.2f", action.upcase, ticker, shares, price, value)
    end
  end
end
