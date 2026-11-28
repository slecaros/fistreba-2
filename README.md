# Portfolio Rebalancer

A small Ruby module that tells you which stocks to sell and which to buy so a portfolio matches its target allocation (for example 40% META, 60% AAPL).

## Usage

```ruby
meta = PortfolioRebalancer::Stock.new("META", 500)
aapl = PortfolioRebalancer::Stock.new("AAPL", 200)

portfolio = PortfolioRebalancer::Portfolio.new(
  stocks: [meta, aapl],
  holdings: { "META" => 10 },
  allocation: { "META" => 0.4, "AAPL" => 0.6 }
)
puts portfolio.rebalance
```

Output of `examples/demo.rb`:

```
Before: META 100.0%
SELL META  6.000000 shares @ 500.00 = 3000.00
BUY  AAPL  15.000000 shares @ 200.00 = 3000.00

After AAPL moves to 250:
SELL META  6.000000 shares @ 500.00 = 3000.00
BUY  AAPL  12.000000 shares @ 250.00 = 3000.00
```

`rebalance` returns an Array of `Trade` (`ticker`, `action`, `shares`, `price`, and a derived `value` that can never disagree with them), sells first, each group sorted by ticker.

## Running

Requires Ruby >= 3.3 (tested on 4.0.10 with minitest 6.1; not CI-tested on 3.3).

```
bundle install
bundle exec rake test
ruby examples/demo.rb
```

## Testing

`bundle exec rake test` runs the Minitest suite with warnings enabled. It covers:

- **Behaviour**: the task's 40/60 example, sells before buys with each group sorted by ticker, an already balanced portfolio, an unallocated holding sold in full, an allocated stock bought from scratch, a zero-value portfolio, a single stock at 100%, exact thirds, a stock neither held nor allocated, cash modelled as a stock priced at 1, and Float weights accepted exactly.
- **Invariants**: buys cost exactly what sells raise, rebalancing twice returns `[]`, `rebalance` does not modify the portfolio, and `update_price` changes the next result.
- **Validation**: bad tickers, prices, shares, weights, keys and collections, plus a `Stock` subclass whose `current_price` returns 0 or a Float.

To try it by hand:

```
irb -Ilib -rportfolio_rebalancer
```

```ruby
include PortfolioRebalancer
meta = Stock.new("META", 500)
aapl = Stock.new("AAPL", 200)
p = Portfolio.new(stocks: [meta, aapl], holdings: { "META" => 10 }, allocation: { "META" => 0.4, "AAPL" => 0.6 })
puts p.rebalance          # SELL META 6, BUY AAPL 15
p.current_weights         # {"META" => (1/1), "AAPL" => (0/1)}
aapl.update_price(250)
puts p.rebalance          # BUY AAPL is now 12 shares
Portfolio.new(stocks: [meta], holdings: {}, allocation: { "META" => 0.5 })  # raises PortfolioRebalancer::Error
```

## Approach

For each stock, the target value is `total * weight` (weight 0 if unallocated), `delta = target - current value`, and the trade is `|delta| / price` shares, a buy if positive and a sell if negative. Because the weights sum to exactly 1 and all arithmetic is exact, three invariants hold:

- buys cost exactly what sells raise (the trades are self-financing);
- applying the trades yields exactly the target weights, so rebalancing again returns `[]`;
- a holding with no allocation is sold in full.

Prices are read once per call into a snapshot, so every trade uses the same prices. The snapshot reads and validates every stock in `stocks`, including ones that are neither held nor allocated. `update_price` on a `Stock` affects the next `rebalance`: stocks are kept by reference so prices stay live, while holdings and allocation are frozen copies. The snapshot also rejects a `current_price` override that returns a Float (it would silently break exactness) or 0 (it would divide by zero). Sells come first because they fund the buys, and `rebalance` does not modify the portfolio.

## Decisions

Alternatives considered and rejected:

- **Positions model** (a Position object per holding): a Hash of ticker to shares is enough for this size.
- **Injected price source**: Stock already has `current_price`; subclasses can override it for a live feed.
- **Rounding to broker precision with leftover cash**: would break exact self-financing and needs a cash concept the task does not have.
- **Float with tolerance**: every comparison would need an epsilon; Rational needs none.
- **BigDecimal**: Rational is core Ruby and exact for division; pass a BigDecimal as `value.to_r`.
- **Ruby's own numeric conversions**: too lenient (`nil.to_r` is 0 and `Rational("1/3")` parses Strings), so `to_rational` accepts only Integer, Rational and Float.
- **Normalizing weights to their sum**: would silently accept typos such as 40/50, so weights must sum to exactly 1.

## Assumptions

- A Stock subclass that overrides `current_price` must return a positive number; it is coerced and checked.
- Shares held are a separate `holdings` input (ticker to shares), since the task does not say where quantities live.
- A subclass overriding `current_price` (e.g. a live feed) still passes an initial positive price to `super`, because `Stock#initialize` validates it.
- `Stock` takes positional arguments (two obvious fields), `Portfolio` takes keywords (three collections).
- Fractional shares are allowed. No fees or taxes, a single currency.
- "APPL" in the task is read as AAPL.
- "Receives the last available price" is read as `update_price` plus `current_price`.
- Cash can be modelled as `Stock.new("CASH", 1)`.
- All validation failures raise `PortfolioRebalancer::Error`, a subclass of `ArgumentError`, so callers can tell them apart from Ruby's own `ArgumentError` (for example a missing keyword).

## Known limitations

- `rebalance`, `total_value` and `current_weights` each take their own price snapshot, so with a live-feed subclass, calling `current_weights` then `rebalance` can see different prices; within one `rebalance` call prices are consistent.

## Precision

- All amounts are exact Rationals internally.
- Displayed values are rounded (shares to 6 decimals, price and value to 2; `Trade#to_s` only formats, the `Trade` itself stays exact), so line items may not add up to the cent.
- Shares must be rounded down to the broker's precision when orders are placed, and very small trades display as 0.000000.
- A Float is converted through its text, so `0.1` becomes exactly 1/10. Repeating fractions should be passed as `Rational(1, 3)`, not `1.0 / 3`.

## Review notes

The plan this was built from, with its review history, is in [docs/PLAN.md](docs/PLAN.md).

## LLM conversations

This was built with Claude Code. [docs/llm-conversations/](docs/llm-conversations/) will contain the export of the main Claude Code session, including the final reports of the subagents (not their full internal transcripts).
