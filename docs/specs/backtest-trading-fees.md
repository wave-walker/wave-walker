# Show total backtest trading fees

Summarize the trading fees already recorded in the existing
backtest ledger and display their effect on starting capital.

## Job story

When I inspect a backtest that lost money
I want to know how much I paid in simulated trading fees
So I can assess how much trading costs contributed to the loss.

## Acceptance criteria

- [ ] Given a backtest with a purchase fee of $200.00 and a
      sale fee of $188.31, when I open its asset pair page,
      then the backtest summary shows $388.31 in total fees.

- [ ] Given $10,000 in starting capital and $388.31 in fees,
      when I inspect the summary, then it shows fees equivalent
      to 3.88% of starting capital.

- [ ] Given a backtest without executions, when I inspect its
      summary, then total fees are $0.00 and 0.00%.

- [ ] Given a backtest with an open position, when I inspect
      its summary, then the executed purchase fee is included.

- [ ] Given trades belonging to different asset pairs or candle
      durations, when I inspect a backtest, then only its own
      trading fees contribute to the total.

- [ ] Given fees with more than 2 decimal places, when the
      total is calculated, then the original decimal values
      are summed before display rounding.

- [ ] Given an existing backtest, when I inspect its summary,
      then the individual ledger entries remain visible and
      portfolio balances remain unchanged.

- [ ] Given the focused Minitest suite, when it runs, then
      model tests verify fee calculations and the existing
      browser test verifies the visible fee summary.

## Where to look

Paths as of 5eda5fa.

- app/models/backtest.rb — starting capital and trade association.
- app/controllers/backtests_controller.rb — existing ledger loading.
- app/views/backtests/show.html.erb — existing trade ledger.
- test/system/asset_pair_backtest_test.rb — browser coverage for
  executed purchases, sales and their fees.
