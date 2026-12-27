# Wave Walker engineering plan

Based on the review of `27602b9`, checked against `6c2821e`. Each section can become a separate pull request. Start with the two release blockers in parallel. Complete candle ordering before changing the index.

For each behavior change, write a failing Minitest first, confirm the failure, then implement and refactor. Use fixtures for persisted examples and stub Kraken at the HTTP boundary. Put new domain logic in `app/models/`. Follow the [project rules](../AGENTS.md).

## 1. Reconcile backtest balances before trusting rankings

[BacktestTradeBuilder](../app/builders/backtest_trade_builder.rb) rounds token quantities using quote currency precision. [BacktestService](../app/services/backtest_service.rb) credits the rounded volume times the execution price.

- [ ] Reproduce the sale of 0.00010 BTC at an execution price of $98,000 with a 2% fee and five quote decimals. The current balance increases by $9.80 despite a recorded $0.196 fee.
- [ ] Define the fee currency and rounding point for buys and sells. Validate and persist token quantity precision separately from quote precision, including a way to populate existing pairs.
- [ ] Give a portfolio domain object responsibility for cash and token balances. Use decimal arithmetic for fees and slippage. Apply each fee exactly once.
- [ ] Test tiny holdings, repeated buys and sells, and a complete round trip.

**Done when** the example credits $9.604, the sold position is empty, and recorded trades reconcile to both balances at the chosen precision.

## 2. Restrict access before public deployment

[ApplicationController](../app/controllers/application_controller.rb) provides no authentication. The [reset job](../app/jobs/reset_backtests_job.rb) operates on every asset pair. Deployment-level protections were outside the review.

- [ ] Inventory [routes](../config/routes.rb), including the mounted jobs dashboard. Document explicitly public endpoints and verify any upstream access controls.
- [ ] Require authentication by default and authorize import changes, resets and job administration. Keep browser CSRF protection enabled.
- [ ] Add integration tests for anonymous, unauthorized and authorized requests.

**Done when** denied requests cannot change import state, enqueue resets or access job administration, and authorized operators can complete each workflow.

## 3. Make candle prices deterministic

Completed in `9d3e41d`. [OHLC generation](../app/services/ohlc_service.rb) orders trades within each asset pair by market timestamp, then by ascending Kraken trade ID.

- [x] Test trades whose IDs and insertion order disagree with market time. Include identical timestamps, empty intervals and trades on interval boundaries.
- [x] Order by market timestamp and use trade ID to break ties. Verify the tie-break rule against the imported data.
- [x] Compare candles generated in one batch and across a boundary with an empty interval.

**Verified** in the [candle tests](../test/services/ohlc_service_test.rb). Imported trades with tied timestamps open at 10 and close at 12. Single and split batches produce identical prices and volumes across an empty interval.

## 4. Bound the cost of candle generation

The reviewed SQLite query plan used only the asset pair key for each time-range lookup. See the [database structure](../db/structure.sql).

- [ ] Record the query plan and elapsed time for a fixed range of candles on a representative history. Include empty intervals.
- [ ] Generate a reversible migration adding a trades index on `(asset_pair_id, created_at, id)`.
- [ ] Repeat the measurement on the same dataset and rerun the candle regression tests. Measure memory for high-volume intervals before deciding whether to change batching.

**Done when** SQLite uses the pair and timestamp bounds, candle values are unchanged, and the pull request records before-and-after timings.

## 5. Define the trend inputs once

[Moving average generation](../app/models/smoothed_moving_average.rb) and [trend interpretation](../app/models/smoothed_trend.rb) define intervals separately. [BulkQuery](../app/models/smoothed_trend/bulk_query.rb) accepts exactly four rows, so an extra indicator can suppress a valid trend.

- [ ] Define one mapping from trend roles to required intervals. Use it for generation, selection and [value assignment](../app/models/smoothed_trend/smma_values.rb).
- [ ] Check the required intervals by identity. Test missing inputs, an extra indicator and a flip on the first position of a new batch.

**Done when** unrelated indicators leave trends unchanged, incomplete inputs produce no false signal, and batch boundaries preserve flips.

## 6. Verify recovery and rebuild historical results

- [ ] Build a small known trade history with independently calculated candles, trends, trades and ending balances. Specify when a signal becomes available and which execution price it can use.
- [ ] Compare uninterrupted, repeated and interrupted runs. Simulate a failed write and verify that progress and results roll back together for the affected pair and duration.
- [ ] Verify that adding future trades cannot change earlier completed decisions.
- [ ] Back up existing data and rehearse a restore. Rebuild affected candles, indicators and backtests on a copy, then compare results before replacing any published rankings.

**Done when** every run produces the same expected records without duplicates or gaps, and changes to historical results can be explained.

## 7. Make setup and operations reproducible

- [ ] Replace the [placeholder README](../README.md) with setup, database preparation, web and worker startup, first import and focused test commands. Document a setup path independent of the personal flake referenced by `.envrc`.
- [ ] Document how to spot a stalled pair by comparing the latest imported trade, completed candle, trend and backtest position for each relevant duration.
- [ ] Document job retries, backup, restore and safe regeneration. Include the checks from section 6.

**Done when** another developer can start from a clean checkout, process a sample pair, identify stale results and rehearse recovery using the documentation alone.
