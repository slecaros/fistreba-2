# frozen_string_literal: true

module PortfolioRebalancer
  class Stock
    attr_reader :ticker

    def initialize(ticker, price)
      unless ticker.is_a?(String) && !ticker.empty?
        raise Error, "ticker must be a non-empty String, got #{ticker.inspect}"
      end

      @ticker = ticker.dup.freeze
      price = PortfolioRebalancer.to_rational(price, "#{ticker} price")
      raise Error, "#{ticker} price must be greater than 0, got #{price.to_f}" unless price.positive?

      @price = price
    end

    def current_price = @price
  end
end
