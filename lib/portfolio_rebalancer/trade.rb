# frozen_string_literal: true

module PortfolioRebalancer
  Trade = Data.define(:ticker, :action, :shares, :price) do
    def value = shares * price

    def to_h = super.merge(value: value)

    def to_s
      format("%-4s %-5s %.6f shares @ %.2f = %.2f", action.upcase, ticker, shares, price, value)
    end
  end
end
