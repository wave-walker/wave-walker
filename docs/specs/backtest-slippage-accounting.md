# Show backtest slippage and total execution costs

Preserve the historical market reference price for each simulated
execution and extend the existing trading fee summary with
slippage and combined execution costs.

## Job story

When I investigate why a backtest lost money
I want to distinguish trading fees from simulated slippage
So I can understand how much execution assumptions contributed
to the result.

## Acceptance criteria

- [x] Given a historical market trade selected for execution,
      when a backtest trade is recorded, then its original market
      price is preserved at full decimal precision.

- [x] Given a purchase of 10 tokens at a market reference price
      of $100 and an execution price of $102, then the recorded
      slippage cost is $20.

- [x] Given a sale of 10 tokens at a market reference price
      of $100 and an execution price of $98, then the recorded
      slippage cost is $20.

- [x] Given identical market and execution prices, then the
      slippage cost is zero.

- [x] Given an open position, then its purchase slippage is
      included in the backtest summary.

- [x] Given a backtest without executions, then slippage and
      combined execution costs are zero.

- [x] Given multiple executions, then slippage is calculated
      individually using executed volume and summed before
      display rounding.

- [x] Given executions belonging to other asset pairs or candle
      durations, then their costs are excluded.

- [x] Given a backtest ledger, when I inspect an execution,
      then I can see its market reference price, execution price,
      volume, slippage cost and trading fee.

- [x] Given a backtest summary, then trading fees, slippage and
      combined execution costs are displayed in USD and as
      percentages of starting capital.

- [x] Given the existing ATOMUSD browser test history, then
      total fees are $388.31, total slippage is $384.31 and
      combined execution costs are $772.63.

- [x] Given an executed trade, then reporting its slippage
      never deducts that cost from portfolio balances again.

- [x] Given interrupted and resumed processing, then reference
      prices and execution costs remain identical to those
      produced by uninterrupted processing.

- [x] Given the focused Minitest suite, then model tests cover
      calculation and precision, execution tests cover recorded
      reference prices and browser tests cover the visible
      ledger and summary.

## Where to look

Paths as of 23a6971.

- app/builders/backtest_trade_builder.rb — original market price
  and existing slippage adjustment.
- app/models/backtest_trade.rb — individual simulated executions.
- app/models/backtest.rb — existing fee summary and starting fund.
- app/models/backtest/portfolio.rb — portfolio settlement.
- app/views/backtests/show.html.erb — ledger and cost summary.
- db/schema.rb — existing execution price and volume columns.
- test/models/backtest_test.rb — fee calculation tests.
- test/system/asset_pair_backtest_test.rb — existing browser
  examples with known reference prices and execution prices.
