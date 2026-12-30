# Show backtest trade performance

Calculate realized trading performance from completed purchases
and sales using the existing backtest ledger.

## Job story

When I investigate the performance of a trading strategy
I want to understand the frequency and magnitude of winning
and losing trades
So I can identify whether the strategy's losses originate from
its success rate or the size of its losses.

## Acceptance criteria

### Completed trades

- [x] Given a purchase followed by a sale of the entire holding,
      then the two executions form one completed round trip.

- [x] Given multiple purchases and sales, then executions are
      paired chronologically by execution timestamp, with range
      position breaking timestamp ties.

- [x] Given a completed round trip, then its entry cost equals
      the settled purchase value plus the purchase fee.

- [x] Given a completed round trip, then its exit proceeds equal
      the settled sale value, which already includes the sale fee.

- [x] Given a completed round trip, then its realized net profit
      or loss equals exit proceeds minus entry cost.

- [x] Given executions with slippage, then slippage is already
      reflected in the execution prices and is never deducted
      a second time.

- [x] Given unspent USD remaining after a purchase, then that
      balance is excluded from the round trip's entry cost.

- [x] Given the existing ATOMUSD browser test history, then
      one completed losing trade is reported with a realized
      loss of $772.63.

### Trade classification

- [x] Given a positive realized result, then the completed
      trade is classified as a win.

- [x] Given a negative realized result, then the completed
      trade is classified as a loss.

- [x] Given a realized result of exactly zero, then the
      completed trade is classified as break-even.

- [x] Given a purchase without a subsequent sale, then the
      position is shown as open and excluded from realized
      performance measurements.

- [x] Given a malformed sequence of executions, then the report
      identifies inconsistent ledger data instead of silently
      producing incorrect measurements.

### Performance measurements

- [x] Given completed trades, then the total number of closed,
      winning, losing and break-even trades is displayed.

- [x] Given completed trades, then win rate equals winning
      trades divided by all completed trades, including
      break-even trades, multiplied by 100.

- [x] Given winning trades, then average win equals the sum
      of their realized profits divided by their count.

- [x] Given losing trades, then average loss equals the sum
      of their realized losses divided by their count and
      is displayed as a negative amount.

- [x] Given completed trades, then total winning profit,
      total losses and net realized profit or loss are shown.

- [x] Given losing trades, then profit factor equals total
      winning profit divided by the absolute value of total
      losses.

- [x] Given realized results of +$150, +$50, -$80, -$20
      and $0, then the report shows 5 closed trades, 2 wins,
      2 losses, 1 break-even trade, a 40% win rate, a $100
      average win, a -$50 average loss, $100 net realized
      profit and a profit factor of 2.00.

- [x] Given completed trades with losses and no wins, then
      profit factor is zero.

- [x] Given no losing trades, then profit factor is displayed
      as unavailable because its denominator is zero.

- [x] Given no completed trades, then all trade counts and
      realized totals are zero and win rate, average win,
      average loss and profit factor are unavailable.

- [x] Given no winning or no losing trades, then the
      corresponding average is unavailable.

### Presentation and correctness

- [x] Given a backtest, when I open its asset pair page,
      then the performance summary appears alongside the
      existing execution cost summary.

- [x] Given completed round trips, then each displays its
      entry timestamp, exit timestamp, entry cost, exit
      proceeds and realized net profit or loss.

- [x] Given an open position, then it is identified separately
      from completed round trips.

- [x] Given executions belonging to other asset pairs or
      candle durations, then their results are excluded.

- [x] Given monetary values with more than 2 decimal places,
      then calculations and classification use their exact
      decimal values before display rounding.

- [x] Given a large execution history, then calculations
      process executions in bounded chronological batches
      and preserve incomplete round trips across batches.

- [x] Given repeated or resumed processing, then completed
      round trips and performance measurements remain identical.

- [x] Given an existing backtest, then generating the report
      leaves portfolio balances, execution records and
      processing progress unchanged.

- [x] Given the focused Minitest suite, then model tests cover
      round trips, classifications, calculations and edge cases,
      and browser tests verify the visible performance summary.

## Where to look

Paths as of 8589d20.

- app/models/backtest.rb — ledger association and existing
  execution cost measurements.
- app/models/backtest_trade.rb — individual execution values
  and slippage calculations.
- app/models/backtest/portfolio.rb — purchase and sale
  settlement rules.
- app/builders/backtest_trade_builder.rb — execution prices,
  quantities and trading fees.
- app/views/backtests/show.html.erb — existing cost summary
  and execution ledger.
- test/models/backtest_test.rb — financial calculation tests.
- test/system/asset_pair_backtest_test.rb — existing browser
  example of a completed losing round trip.
- test/integration/market_data_pipeline_test.rb — settlement,
  replay and recovery examples.
