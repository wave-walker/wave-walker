# Wave Walker engineering plan

Based on the review of `27602b9`, checked against `6c2821e`. Each section can become a separate pull request. Wave Walker is in local development. Complete section 2 before exposing the app publicly.

For each behavior change, write a failing Minitest first, confirm the failure, then implement and refactor. Use fixtures for persisted examples and stub Kraken at the HTTP boundary. Put new domain logic in `app/models/`. Follow the [project rules](../AGENTS.md).

## 1. Reconcile backtest balances before trusting rankings

Completed in `56373d9`. [Backtest::Portfolio](../app/models/backtest/portfolio.rb) preserves unspent cash on buys and credits net USD proceeds on sales.

- [x] Reproduce the sale of 0.00010 BTC at an execution price of $98,000 with a 2% fee and five quote decimals. The original balance increased by $9.80 despite a recorded $0.196 fee.
- [x] Define the fee currency and rounding point for buys and sells. Validate and persist token quantity precision separately from quote precision, using Kraken’s `lot_decimals` on import and refresh.
- [x] Give a portfolio domain object responsibility for cash and token balances. Use decimal arithmetic for fees and slippage. Apply each fee exactly once.
- [x] Test tiny holdings, repeated buy and sell signals, and a complete round trip.

**Verified** in the [backtest regression tests](../test/services/backtest_service_test.rb). The sale credits $9.604 after a $0.196 fee and leaves zero BTC.

## 2. Restrict access before public deployment

[ApplicationController](../app/controllers/application_controller.rb) provides no authentication. The [reset job](../app/jobs/reset_backtests_job.rb) operates on every asset pair. Deployment-level protections were outside the review.

- [ ] Inventory [routes](../config/routes.rb), including the mounted jobs dashboard. Document explicitly public endpoints and verify any upstream access controls.
- [ ] Require authentication by default and authorize import changes, resets and job administration. Keep browser CSRF protection enabled.
- [ ] Add integration tests for anonymous, unauthorized and authorized requests.

**Done when** denied requests cannot change import state, enqueue resets or access job administration, and authorized operators can complete each workflow.

## 3. Make candle prices deterministic

Completed in `2828564`. [OHLC generation](../app/services/ohlc_service.rb) orders trades within each asset pair by market timestamp, then by ascending Kraken trade ID.

- [x] Test trades whose IDs and insertion order disagree with market time. Include identical timestamps, empty intervals and trades on interval boundaries.
- [x] Order by market timestamp and use trade ID to break ties. Verify the tie-break rule against the imported data.
- [x] Compare candles generated in one batch and across a boundary with an empty interval.

**Verified** in the [candle tests](../test/services/ohlc_service_test.rb). Imported trades with tied timestamps open at 10 and close at 12. Single and split batches produce identical prices and volumes across an empty interval.

## 4. Bound the cost of candle generation

Measured with SQLite 3.54.1 and a temporary copy of the schema. The synthetic history for one pair contained 1,000,000 older trades, 24 hourly intervals with 100 trades each except every fourth hour (empty), and a separate 50,000-trade hour. After warming up one hour, each run called `OhlcService` for the same 24 intervals and rolled back the inserts afterward.

Before indexing, SQLite searched `sqlite_autoindex_trades_1 (asset_pair_id=?)` and used a temporary B-tree for ordering. The three runs took 2.1064, 2.1359 and 2.1203 seconds (median 2.1203).

- [x] Record the query plan and elapsed time for a fixed range of candles on a representative history. Include empty intervals.
- [x] Generate a reversible migration adding a trades index on `(asset_pair_id, created_at, id)`.
- [x] Repeat the measurement on the same dataset and rerun the candle regression tests. Measure memory for high-volume intervals before deciding whether to change batching.

**Verified** after `fe55533`. SQLite used `asset_pair_id=? AND created_at>? AND created_at<?` with no temporary sort. The same 24 candles took 0.1016, 0.0846 and 0.0357 seconds (median 0.0846, about 25× faster). Checksums of positions and all five candle values matched before and after indexing, including the empty intervals and the separate high-volume hour. The migration ran up, down and up on the benchmark database.

The 50,000-trade hour increased peak resident memory by 82 MiB before indexing and 86 MiB afterward in separate Rails processes. These single observations do not establish a memory regression. The index limits the history scanned, but the service still loads every trade in one candle. Keep batching unchanged for now and compare peak interval sizes with worker memory limits before changing it.

## 5. Define the trend inputs once

Completed. [SmoothedTrend::SMMA_INTERVALS](../app/models/smoothed_trend.rb) maps each role to its interval. Generation, queries and value assignment share that mapping.

- [x] Define one mapping from trend roles to required intervals. Use it for generation, selection and [value assignment](../app/models/smoothed_trend/smma_values.rb).
- [x] Check the required intervals by identity. Test missing inputs, an extra indicator and a flip on the first position of a new batch.

**Verified** in the [trend tests](../test/models/smoothed_trend_test.rb). A fifth indicator leaves a bullish signal intact and cannot replace a missing interval. With one position per batch, a bearish reversal flips once and the next bearish position stays unflipped.

## 6. Verify recovery and rebuild historical results

- [x] Verify the [hourly pipeline](../test/integration/market_data_pipeline_test.rb) from a synthetic Kraken response through settlement. The current simulation considers a candle complete when imports reach 10 seconds past its end. The [execution rules](domains/backtest-execution.md) use the first market trade strictly after candle close plus five seconds, with 2% adverse slippage and a 2% USD fee.
- [x] Replay the same six trades from the saved import cursor. Verify that trades, hourly candles, moving averages, trends, simulated trades, balances and processing positions remain unchanged.
- [x] Verify hourly backtest recovery after a failed progress update. Reject the update after the sale is inserted, check that the entire saved buy checkpoint survives, then retry from persisted state. Compare balances, positions and ledger entries with an uninterrupted run, excluding write timestamps.
- [x] Verify that importing the sale later preserves the original buy and matches the ledger and balances of a single run.
- [x] During the [local recovery rehearsal](recovery.md) in section 7, restore a backup to a separate database and rebuild affected candles, indicators and backtests. Compare the results with the original and explain any differences. There are no production rankings to replace.

**Done when** every run produces the same expected records without duplicates or gaps, and changes to historical results can be explained.

## 7. Make setup and operations reproducible

- [x] Document setup without the personal flake, database preparation, web and worker startup, first import and focused test commands in the [README](../README.md).
- [x] Use [Asset Pairs](../app/views/asset_pairs/index.html.erb) to compare the latest trade with candle, trend and backtest progress for each timeframe. Refresh after the relevant scheduling interval to check for stalled progress. Inspect failures and retry jobs in Mission Control.
- [x] Document [job retries, backup, restore and safe regeneration](recovery.md). Include the checks from section 6.

**Done when** another developer can start from a clean checkout, process a sample pair, identify stale results and rehearse recovery using the documentation alone.
