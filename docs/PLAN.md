# Implementation plan: Portfolio rebalancer (v7, final candidate)

## Task (verbatim)
> You're building a portfolio management module, part of a personal investments and trading app.
> Construct a simple Portfolio class that has a collection of Stocks. Assume each Stock has a "Current Price" method that receives the last available price. Also, the Portfolio class has a collection of "allocated" Stocks that represents the distribution of the Stocks the Portfolio is aiming (i.e. 40% META, 60% APPL).
> Provide a portfolio rebalance method to know which Stocks should be sold and which ones should be bought to have a balanced Portfolio based on the portfolio's allocation.
> Add documentation/comments to understand your thinking process and solution.
> Important: If you use LLMs that's ok, but you must share the conversations.

## Decisions fixed by the user
- Ruby. Tested on Ruby 4.0.10 with minitest 6.1, and `Gemfile.lock` is committed. The code is intended to run on Ruby >= 3.3, so it uses no 3.4+ syntax such as the `it` block parameter. It has not been CI-tested on 3.3.
- Fractional shares are allowed.
- The LLM conversations are shared by exporting the main session (`/export`) into `docs/llm-conversations/`. The export includes the subagents' final reports, not their full internal transcripts. The README states this as what the user chose to include, not as an exact description of the export format.

## Guiding principle
The task asks for a *simple* Portfolio class. The rebalance algorithm and its invariants are the headline. Validation exists only to protect correctness: exactness, no division by zero, no silent data loss. It is not meant to defend against every possible input.

## Review history (fight-me + devil's advocate, seven rounds (v1 to v7))
- **v1 → v2**
  - Switched from BigDecimal to core `Rational`. In Ruby 4, BigDecimal is a bundled gem rather than a default one, and `BigDecimal(Rational(1,3))` raises.
  - Kept shares exact, so the trades pay for themselves exactly and never sell more than is held.
  - Dropped `min_trade_value`, because skipping small trades broke the buy/sell balance.
  - Keyed everything by ticker.
  - Added `update_price`.
- **v2 → v3**
  - Added a whitelist for converting numbers. Verified: `Rational(nil)` raises TypeError, `nil.to_r` returns 0, and `Complex#to_r` raises RangeError.
  - Dropped numbers given as Strings.
  - Format output with `format`.
  - Made `Trade` a `Data.define`.
- **v3 → v4**
  - Dropped ticker normalization. It caused key collisions, so tickers are now exact Strings.
  - Defined which error class each case raises.
  - Made `holdings:` required.
  - Derived `Trade#value` instead of storing it.
  - Recorded the Minitest 6 constraints.
  - Defined which keys `current_weights` returns.
  - Added the export step.
- **v4 → v5**
  - Collections are frozen copies. The Stock objects are kept by reference, because freezing them would make `update_price` raise FrozenError.
  - A missing holding means 0 shares.
  - `Trade#to_h` includes `value`.
  - The idempotence test uses a test helper rather than an `apply` method.
  - Tests check the exact error class, because `assert_raises` also accepts subclasses.
- **v5 → v6 (simplification)**
  - Removed re-validation of snapshot prices for Stock subclasses, along with its call-counting and bad-subclass tests. This defended against a case the task does not raise, and `Stock` already guarantees a valid Rational price.
  - Reduced validation to the checks that protect correctness.
  - Merged the hint messages into one.
  - Marked `to_rational` as `@api private` and test it only through the public API.
  - Rejected normalizing weights to their sum, because it would silently accept typos such as 40/50.
- **v6 → v7**
  - Brought back the snapshot price check as a single line, `to_rational(stock.current_price)` plus `> 0`. Subclasses are accepted, and overriding `current_price` (for example with a live feed) is the natural extension point. Verified that `Rational(1,3) * 2.5` is a Float, which breaks exactness, and that a price of 0 leads to ZeroDivisionError. This is exactly what the guiding principle protects. One test row covers it; the call-counting tests are not brought back.
  - Dropped `InvalidPortfolio`. Everything now raises `ArgumentError`, and the message names the field and ticker. This keeps Stock and Portfolio consistent.
  - Added Hash type checks for holdings and allocation.
  - `Trade#to_s` now shows the price.
  - Added an ordering test, a non-numeric weight row and a non-String ticker row.
- **v7 -> implementation**
  - Reintroduced `PortfolioRebalancer::Error < ArgumentError` so callers can tell validation failures from Ruby's own ArgumentError (e.g. a missing keyword).
  - `to_rational(value, what)` takes a field label for error messages.
  - Ruby requirement raised to >= 3.3 (minitest 6.1 depends on prism 2.1, which requires Ruby >= 3.3).

## Completion criteria
1. **`PortfolioRebalancer.to_rational(x)`** (`@api private`)
   - Accepts Integer, Rational, and finite Float. A Float is converted through its text, `Rational(x.to_s)`, so 0.1 becomes 1/10.
   - Anything else raises `PortfolioRebalancer::Error` (an `ArgumentError`): nil, booleans, Strings, Symbols, Complex, Infinity and NaN. TypeError and RangeError never escape.
2. **`Stock.new(ticker, price)`**
   - `ticker` must be a non-empty String. It is stored as `ticker.dup.freeze`, exactly as given, with no case folding.
   - `current_price` returns the last price as a Rational. `update_price(price)` receives a new last price. The price must be > 0.
   - Invalid input raises `PortfolioRebalancer::Error` (an `ArgumentError`).
3. **`Portfolio.new(stocks:, holdings:, allocation:)`** (all three keywords are required)
   - `stocks` is a non-empty Array of `Stock` with unique tickers. It is checked with `is_a?`, so subclasses are accepted. This is where prices come from.
   - `holdings` maps ticker to shares, e.g. `{ "META" => shares }`, with shares >= 0. A stock missing from holdings has 0 shares.
   - `allocation` maps ticker to weight, e.g. `{ "META" => weight }`.
     - Each weight must be >= 0, and the weights must sum to exactly 1. With Rational the comparison is exact.
     - If they don't, the error message shows the actual sum and one hint: weights are fractions (0.4 for 40%), and repeating fractions should be passed as exact Rationals, e.g. `Rational(1, 3)`.
   - Every key in holdings and allocation must be a String ticker present in `stocks`.
   - `holdings` and `allocation` must be Hashes. Any invalid input, including a failed number conversion, raises `PortfolioRebalancer::Error` (an `ArgumentError`), with a message that names the field and the ticker. The empty-`stocks` check is redundant with the other checks; it stays only for a clearer message.
   - The collections are stored as frozen copies. The Stock objects are kept by reference, so prices stay live: `update_price` affects the next `rebalance`.
4. **`Portfolio#rebalance`** returns an Array of `Trade`.
   - Each Trade has `ticker`, `action` (:buy/:sell), `shares` (a Rational > 0) and `price`. `value` is a method that returns shares * price.
   - Sells come first, because they fund the buys. Each group is sorted by ticker.
   - The method changes nothing. It builds one private snapshot of prices (`{ticker => price}`) per call, so all trades use the same prices. Each price passes through `to_rational` and a `> 0` check, raising `PortfolioRebalancer::Error` (an `ArgumentError`) naming the ticker. This is the contract for subclasses that override `current_price`. `total_value` and `current_weights` use the same private snapshot method.
5. **Algorithm**
   - Compute `total = Σ shares_i * price_i`.
   - For each stock, `target = total * weight`, with weight 0 if the stock isn't allocated. Then `delta = target - current_value` and `shares = |delta| / price`. Skip the stock if `delta == 0`.
   - Because Σw = 1 and the arithmetic is exact, three invariants hold:
     - buy value equals sell value exactly;
     - the weights after the trades equal the allocation exactly, so rebalancing again returns [];
     - a holding with no allocation is sold in full, exactly.
6. **Helpers**
   - `total_value` returns a Rational.
   - `current_weights` returns `{ticker => Rational}` for every stock in `stocks`, or `{}` when the total is 0.
   - `Trade#to_h` returns the Data fields plus `value`.
   - `Trade#to_s` uses `format`, which is exact for Rational and rounds half away from zero. It shows shares to 6 decimals and both price and value to 2.
7. **Tests** (Minitest 6 API: `assert_nil`, no mock or stub; validation tests use `assert_raises(PortfolioRebalancer::Error)` and check the message)
   - **Behaviour:**
     - the task's 40/60 META/AAPL example;
     - ordering: sells come before buys, and each group is sorted by ticker (multi-stock case, full Array asserted);
     - an already balanced portfolio returns [];
     - a holding with no allocation is sold in full, exactly;
     - an allocated stock that isn't held is bought;
     - a zero-value portfolio returns [] and `current_weights` returns {};
     - a single stock at 100%;
     - three stocks at Rational(1,3) each;
     - a stock that is neither held nor allocated produces no trade;
     - self-financing holds exactly;
     - idempotence: a test helper applies the trades to a new Portfolio, which then rebalances to [];
     - rebalancing does not change the portfolio;
     - `update_price` changes the result;
     - cash modelled as `Stock.new("CASH", 1)` gets invested;
     - Float weights 0.4/0.6 are accepted exactly;
     - `Trade#to_s` and `#to_h`.
   - **Validation**, as table-driven rows:
     - Stock: empty or non-String ticker; nil, String, zero, negative or Infinity price.
     - Portfolio:
       - negative shares;
       - negative weight;
       - weights that don't sum to 1, including three weights of `1.0/3` (check that the hint appears in the message);
       - an unknown ticker in holdings or allocation;
       - a non-String key;
       - duplicate tickers in `stocks`;
       - empty `stocks`;
       - non-numeric shares or weight (conversion error);
       - holdings or allocation that is not a Hash;
       - a Stock subclass whose `current_price` returns 0 makes `rebalance` raise, naming the ticker.
8. **Docs**
   - Comments on public methods explain why the code works the way it does.
   - The README covers:
     - **Approach:** the algorithm and its invariants come first.
     - **Decisions:** one line each on the alternatives rejected (positions model, injected price source, broker-precision rounding with leftover cash, Float with tolerance, BigDecimal (pass `.to_r`), normalizing weights).
     - **Assumptions:** subclasses that override `current_price` must return a positive number (it is coerced and checked); Stock takes positional arguments (two obvious fields) while Portfolio takes keywords (three collections); no fees or taxes; a single currency; "APPL" read as AAPL; "receives the last available price" read as `update_price` plus `current_price`; cash as a stock priced at 1.
     - **Precision:**
       - all amounts are exact Rationals internally;
       - display values are rounded, so line items may not add up to the cent;
       - shares must be rounded down to the broker's precision when orders are placed;
       - very small trades display as 0.000000;
       - how Floats are converted.
     - How to run and test.
     - A note on the LLM conversations.
   - `examples/demo.rb` runs and prints only `to_s` output, never raw Rationals.
9. **Checks:** `bundle exec rake test` passes. The test task runs with warnings enabled and produces none.

## Out of scope
Deposits and withdrawals as a concept, fees, taxes and tax lots, broker precision limits, order execution, and multiple currencies.

## File layout
```
Gemfile, Gemfile.lock        # dev only: minitest (>= 5.16, resolves to 6.1), rake
Rakefile                     # default task: test
lib/portfolio_rebalancer.rb  # requires + to_rational
lib/portfolio_rebalancer/stock.rb
lib/portfolio_rebalancer/trade.rb
lib/portfolio_rebalancer/portfolio.rb
test/test_helper.rb
test/stock_test.rb
test/portfolio_test.rb
examples/demo.rb
README.md
docs/PLAN.md
docs/llm-conversations/      # session export, added in the final commit
```

## Delivery
1. Create branch `feature/portfolio-rebalancer`, implement, commit, and open a PR to `main`.
2. An independent agent runs `/pr-review` on the PR. The orchestrator judges each finding, and an agent pushes the accepted fixes to the same PR.
3. Final step: the user runs `/export` into `docs/llm-conversations/`. It is committed as the last commit on the same PR, and the README link is checked.
