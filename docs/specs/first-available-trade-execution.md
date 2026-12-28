# Execute backtest signals at the first available market trade

Use existing historical market trades to execute backtest signals
after a five-second processing delay, retaining the existing
portfolio accounting and displaying executions in the asset pair's
backtest ledger.

## Job story

When I review the historical performance of a trading strategy
I want to see executions based on market prices available after
the strategy generated its signals
So I can evaluate the strategy without assuming that I could
trade at a closing price that was already historical.

## Acceptance criteria

- [ ] Given a bullish signal from a candle ending at 11:00:00,
  when market trades occur at 11:00:02, 11:00:05 and 11:00:06,
  then the backtest buys using the 11:00:06 trade as its reference
  price. A reference price of $100 produces an execution price
  of $102.

- [ ] Given a neutral signal while holding tokens, when the first
  eligible market trade has a price of $100, then the backtest
  sells the entire holding at $98. Both purchases and sales apply
  the existing 2% trading fee exactly once and preserve the existing
  precision and balance rules.

- [ ] Given multiple eligible trades, when selecting an execution
  price, then the earliest trade for the same asset pair wins.
  Equal timestamps are resolved by ascending exchange trade ID.
  Historical volume and trade direction do not restrict execution.
  A purchase that rounds to zero tokens incurs no fee and consumes
  the signal.

- [ ] Given an actionable signal without an eligible market trade,
  when processing finishes, then no execution occurs and balances
  remain unchanged. When an eligible trade subsequently arrives,
  the next backtest run executes the pending signal without
  requiring another completed candle.

- [ ] Given a pending signal, when a newer signal becomes available
  before execution or at exactly the same timestamp as an eligible
  trade, then the newer signal supersedes the older one. An
  unactionable replacement cancels the previous intention without
  creating a trade. A candle without a new signal preserves the
  pending signal.

- [ ] Given the same market history, when it is processed in one
  run, in installments or repeatedly, then the resulting execution
  timestamps, prices, fees, balances and pending signals are
  identical. No signal executes twice and completed executions
  remain unchanged.

- [ ] Given completed executions, when I open an asset pair's
  backtest ledger, then I see the actual execution timestamp,
  action, token volume, adjusted execution price, fee and settled
  value. Chart markers identify signals without presenting their
  candle timestamps as execution timestamps.

- [ ] Given existing backtest results calculated using candle
  closing prices, when the new execution rules become available,
  then those results remain intact until explicitly reset and
  cannot silently accumulate executions under the new rules.

- [ ] Given the automated test suite, when the execution scenarios
  run against deterministic historical data, then they verify the
  timing boundaries, ordering, pending signals, supersession,
  accounting and incremental processing without live exchange
  requests. A browser test verifies the displayed execution.

## Where to look

Paths as of `76aa65e`. Where the code was, not what to build.

- `docs/domains/backtest-execution.md` — approved execution language,
  chronological rules and default assumptions.
- `app/jobs/backtest_job.rb` — the current processing boundary only
  considers newly generated trends.
- `app/services/backtest_service.rb` — existing signal selection,
  portfolio settlement and processing progress.
- `app/models/trade.rb` — existing chronological market ordering,
  including the exchange trade ID tie-breaker.
- `app/views/backtests/show.html.erb` — the existing ledger currently
  displays candle start times.
- `test/integration/market_data_pipeline_test.rb` — deterministic
  historical processing and accounting regression coverage.
  Run `bin/rails test test/integration/market_data_pipeline_test.rb`.
