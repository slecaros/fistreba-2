# frozen_string_literal: true

module PortfolioRebalancer
  # A tradable instrument with a last known price.
  #
  # Subclasses may override #current_price (for example to read a live feed);
  # Portfolio coerces and checks whatever they return.
  class Stock
    # @return [String] the ticker exactly as given (no case folding)
    attr_reader :ticker

    # @param ticker [String] non-empty
    # @param price [Integer, Rational, Float] last price, greater than 0
    # @raise [Error] on invalid input
    def initialize(ticker, price)
      unless ticker.is_a?(String) && !ticker.empty?
        raise Error, "ticker must be a non-empty String, got #{ticker.inspect}"
      end

      @ticker = ticker.dup.freeze
      update_price(price)
    end

    # @return [Rational] the last available price
    def current_price = @price

    # Records a new last price.
    #
    # @param price [Integer, Rational, Float] greater than 0
    # @raise [Error] if the price is not a positive number
    def update_price(price)
      price = PortfolioRebalancer.to_rational(price, "#{ticker} price")
      raise Error, "#{ticker} price must be greater than 0, got #{price.to_f}" unless price.positive?

      @price = price
    end
  end
end
