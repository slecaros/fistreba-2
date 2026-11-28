# frozen_string_literal: true

module PortfolioRebalancer
  class Error < ArgumentError; end

  def self.to_rational(value, what)
    case value
    when Integer, Rational then value.to_r
    when Float then float_to_rational(value, what)
    else
      raise Error, "#{what} must be an Integer, Rational or Float, got #{value.inspect} " \
                   "(pass a BigDecimal as value.to_r)"
    end
  end

  def self.float_to_rational(value, what)
    raise Error, "#{what} must be finite, got #{value}" unless value.finite?

    Rational(value.to_s)
  end
  private_class_method :float_to_rational
end

require_relative "portfolio_rebalancer/stock"
require_relative "portfolio_rebalancer/trade"
require_relative "portfolio_rebalancer/portfolio"
