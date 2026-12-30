# Strategy research plan

Start with [01 — Trading fee summary](specs/backtest-trading-fees.md).
The first five slices explain historical performance. By slice 09 we
can repeat the same strategy under different cost assumptions. By
slice 13 we can compare individual strategies with a combination.

Use the [strategy research model](domains/strategy-research.md),
[execution rules](domains/backtest-execution.md) and
[numerical rules](domains/numerical-correctness.md) together.

## Tracking

The checklist below is the source of truth for progress. An unchecked
slice is planned. When work starts, mark it **In progress** and link
its detailed specification under docs/specs/ from the slice title.
When the outcome is demonstrated and focused tests pass, check the
box, remove the progress label and record the commit or PR and test
evidence here. Update dependencies and open decisions in the same change.

Numbers give the suggested order. Dependencies identify the earlier
slices needed for each outcome. S, M and L indicate relative effort.
Start each behavior change with a failing Minitest and follow
[the project rules](../AGENTS.md).

| Done | Slice | Size | Depends on |
| --- | --- | --- | --- |
| [x] | [01 Trading fee summary](#01-trading-fee-summary) | S | — |
| [x] | [02 Slippage accounting](#02-slippage-accounting) | S | 01 |
| [x] | [03 Trade performance](#03-trade-performance) | M | 01 |
| [ ] | [04 Equity, maximum drawdown and Calmar ratio](#04-equity-maximum-drawdown-and-calmar-ratio) | M | — |
| [ ] | [05 Buy-and-hold benchmark](#05-buy-and-hold-benchmark) | M | 04 |
| [ ] | [06 Independent backtest runs](#06-independent-backtest-runs) | L | 02, 03, 05 |
| [ ] | [07 Historical evaluation periods](#07-historical-evaluation-periods) | M | 06 |
| [ ] | [08 Execution scenarios](#08-execution-scenarios) | M | 06 |
| [ ] | [09 Experiment comparison](#09-experiment-comparison) | M | 07, 08 |
| [ ] | [10 Versioned strategies](#10-versioned-strategies) | M | 06 |
| [ ] | [11 Configurable strategy parameters](#11-configurable-strategy-parameters) | M | 10 |
| [ ] | [12 Second independent strategy](#12-second-independent-strategy) | M | 10 |
| [ ] | [13 Combined strategies](#13-combined-strategies) | M | 09, 12 |
| [ ] | [14 Position sizing](#14-position-sizing) | M | 10 |
| [ ] | [15 Protective exits](#15-protective-exits) | L | 14 |
| [ ] | [16 Research validity checks](#16-research-validity-checks) | M | 07 |
| [ ] | [17 Out-of-sample evaluation](#17-out-of-sample-evaluation) | M | 09, 10, 16 |
| [ ] | [18 Parameter search and walk-forward evaluation](#18-parameter-search-and-walk-forward-evaluation) | L | 11, 17 |

## Milestone 1 — Understand the losses

### 01 Trading fee summary

Implemented in `23a6971`. Verified with `bin/rails test test/models/backtest_test.rb test/system/asset_pair_backtest_test.rb` (11 tests, 23 assertions).

Show total USD fees and their percentage of starting capital above
the existing ledger. Follow the [full specification](specs/backtest-trading-fees.md).

**Done when** the user can see the exact fee total rounded for display,
including fees on open positions, without changing portfolio balances.

### 02 Slippage accounting

[Full specification](specs/backtest-slippage-accounting.md)

Verified with 39 focused tests and 160 assertions covering execution,
accounting, replay, recovery and the browser ledger. The migration
rolled back and reapplied on the test database.

Preserve each execution's market reference price. Multiply executed
volume by the adverse price difference, reversing the sign for sales.
Show fees, slippage and combined costs separately. Both costs are
already reflected in settlement.

**Done when** each cost can be traced to a trade and a one-token buy
at $102 and sale at $98 against $100 references show $4 total slippage.

### 03 Trade performance

[Full specification](specs/backtest-trade-performance.md)
Verified with 29 focused tests and 150 assertions covering round trips,
metrics, batching, pipeline recovery and the browser report.

Match purchases to subsequent sales. Report realized net profit or
loss per round trip, win rate, average win, average loss and profit
factor. List open positions separately. Mark undefined ratios unavailable.

**Done when** the report distinguishes frequent small losses from
occasional large losses and excludes open positions from closed counts.

### 04 Equity, maximum drawdown and Calmar ratio

At each completed evaluation candle, value cash and open holdings at
the available close. Track the running peak from starting equity and
chart equity and drawdown. Preserve progress across retries.

Show these metrics for the full evaluation period, excluding warm-up.
Use net equity after trading costs and round only for display.

- **Maximum drawdown** is the largest observed decline from a prior
  peak, expressed as a positive percentage. At each candle close,
  calculate `(running peak − equity) / running peak`. Show the peak
  and trough dates. Label the measurement as candle-close drawdown
  because it can miss losses within a candle.
- **Compound annual growth rate (CAGR)** is
  `(ending equity / starting equity) ^ (365 / elapsed days) − 1`.
  Measure elapsed time in UTC, including fractional days.
- **Calmar ratio** is CAGR divided by maximum drawdown, both as
  decimals over the same period. Preserve negative results. Show
  “N/A” with a reason for zero drawdown, missing data or zero elapsed
  time. Flag periods under 365 days as short annualized estimates.

**Done when** a 365-day run with equity of $10,000 → $12,000 → $9,000
→ $11,000 shows 25% maximum drawdown, 10% CAGR and a Calmar ratio of
0.40. Ending instead at $9,000 gives −0.40. A steadily rising run
shows 0% maximum drawdown and no Calmar ratio. Replay reproduces the
metrics and series without duplicate points.

### 05 Buy-and-hold benchmark

Buy once at the first eligible opportunity in the evaluation period.
Apply the same execution assumptions and valuation times. Compare
strategy, passive holding and unchanged cash on one chart.

**Done when** the user can see each return, maximum drawdown and Calmar
ratio using the same valuation schedule, plus the strategy's difference
from buy-and-hold in return percentage points over identical dates.

## Milestone 2 — Reproducible experiments

### 06 Independent backtest runs

Start another run from an asset pair and retain earlier results.
The current pair and duration key cannot distinguish these runs.
Scope trades, equity, balances, pending signals and progress to each
run. Show running, completed and failed states. Keep scheduled work
and resets from overwriting saved research.

**Done when** two hourly BTC/USD runs coexist, and retrying an
interrupted run neither duplicates trades nor changes the other run.

### 07 Historical evaluation periods

Select start and end dates, record the history used and verify coverage.
Use earlier candles only for indicator warm-up. Distinguish missing
history from quiet intervals. Exclude executions outside the period.

**Done when** two periods can be evaluated independently and later
imports cannot silently change the history of a saved run.

### 08 Execution scenarios

Freeze fee, adverse slippage and processing delay per run. Offer the
existing 2% fee and 2% slippage, a diagnostic with both at zero and
custom settings. Keep the 5-second delay in both presets.

**Done when** the same strategy can run under both presets without
changing earlier results. A flat-price round trip in the zero-cost
scenario incurs no fees or slippage.

### 09 Experiment comparison

Group runs in a named experiment. Show return, fees, slippage,
maximum drawdown, CAGR, Calmar ratio, closed trades and benchmarks
side by side. Show the evaluation dates and candle duration, flag
different valuation frequencies and exclude unavailable ratios from
rankings. Identify changed
assumptions and flag incompatible history, dates or starting capital.

**Done when** a user can isolate the effect of costs by comparing the
same strategy under both presets and distinguish a separate simulation
from adding costs back to an existing ledger.

## Milestone 3 — Develop multiple strategies

### 10 Versioned strategies

Select Smoothed Trend by name and version when creating a run.
Preserve the version, decision reasons and supporting indicator values.

**Done when** the existing example history produces identical signals,
executions and balances through the selectable strategy.

### 11 Configurable strategy parameters

Expose and validate the four moving-average intervals. Preserve each
configuration and calculate indicators independently for each candidate.

**Done when** the user can compare the existing 16/19/25/28 intervals
with another valid configuration without editing code or overwriting
the first candidate's indicators.

### 12 Second independent strategy

Add Momentum using price change over a configurable lookback. Define
entry and exit thresholds, boundary behavior and warm-up. Show the
observed change and the reason for each decision.

**Done when** Momentum can run independently on the same history and
execution assumptions as Smoothed Trend.

### 13 Combined strategies

Define whether recommendations persist between candles before coding.
For confirmation, buy when both strategies recommend buying, sell when
either recommends selling and otherwise emit no new signal. Preserve
both inputs and the outcome. Reject circular combinations.

**Done when** one experiment compares Trend, Momentum and confirmation,
and every combined decision can be explained from its inputs.

## Milestone 4 — Manage risk

### 14 Position sizing

Choose the fraction of available capital committed to a purchase.
Keep fees within the budget, retain unused cash and prevent overspending.

**Done when** the user can test 25%, 50% and 100% allocations on the
same signals and reconcile each portfolio after settlement.

### 15 Protective exits

Configure stop-loss and take-profit thresholds. Use chronological
market trades to detect triggers. Define delay and precedence against
strategy exits and record the exit reason.

**Done when** a price gap beyond a threshold settles at the eligible
execution price and competing exits cannot sell the holding twice.

## Milestone 5 — Validate strategies

### 16 Research validity checks

Replay truncated histories and compare earlier decisions. Check
warm-up sensitivity and repeatability across batch sizes and retries.
Report the first differing decision and its inputs.

**Done when** an intentionally future-dependent test strategy fails
the check and a deterministic strategy passes across batch boundaries.

### 17 Out-of-sample evaluation

Separate development, validation and holdout periods chronologically.
Freeze the candidate before showing holdout results. Record disclosure
and keep each period's performance separate.

**Done when** a user can evaluate a frozen candidate and any revision
informed by those results can no longer treat the same history as unseen.

## Milestone 6 — Automate research

### 18 Parameter search and walk-forward evaluation

Bound the parameter search and execute candidates in background jobs.
Preserve all attempts, including failures. Select using declared
criteria on earlier data and evaluate on each subsequent window.
Report stability across windows. Reassess the size of this slice after
measuring experiment throughput.

**Done when** each window shows which parameters were selected, what
history informed selection and how the candidate performed afterward.

## Scope and open decisions

Start with single-pair portfolios, manually defined candidates and
confirmation as the first combination. Shared capital across assets,
independent strategy budgets, paper trading and live trading remain
outside this plan.

Resolve period boundaries in 07, realistic account assumptions in 08,
recommendation persistence in 13 and risk limits in 14–15. Record each
decision in the relevant specification and reconcile it with the
domain model.
