# frozen_string_literal: true

# Computes the buy and sell trades that bring a portfolio to a target allocation.
#
# All money and share amounts are exact Rationals. Floats would make the
# trades only approximately self-financing and would force tolerances into
# every comparison.
module PortfolioRebalancer
  # Raised for every validation failure in this library, so callers can tell
  # it apart from Ruby's own ArgumentError (for example a missing keyword).
  class Error < ArgumentError; end

  # Converts a number to an exact Rational, or raises Error.
  #
  # A whitelist is used because Ruby's own conversions are too lenient:
  # nil.to_r is 0, and Rational("1/3") parses Strings.
  # A Float goes through its text so that 0.1 becomes 1/10 rather than the
  # 55-digit binary expansion.
  #
  # @api private
  # @param value [Integer, Rational, Float]
  # @param what [String] field name used in the error message
  # @return [Rational]
  def self.to_rational(value, what)
    case value
    when Integer, Rational then value.to_r
    when Float
      raise Error, "#{what} must be finite, got #{value}" unless value.finite?

      Rational(value.to_s)
    else
      raise Error, "#{what} must be an Integer, Rational or Float, got #{value.inspect} " \
                   "(pass a BigDecimal as value.to_r)"
    end
  end
end

require_relative "portfolio_rebalancer/stock"
require_relative "portfolio_rebalancer/trade"
require_relative "portfolio_rebalancer/portfolio"
