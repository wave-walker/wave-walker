# Numerical correctness

Wave Walker must preserve the values Kraken reports and the exact
results of calculations that depend on them. Exchange rules constrain
what a backtest can execute. Display rounding affects only what a
reader sees.

These are domain requirements. The current implementation still
[rounds the initial moving average](../../test/models/smoothed_moving_average_test.rb)
and uses [existing portfolio rounding rules](../engineering-plan.md#1-reconcile-backtest-balances-before-trusting-rankings).
The [open questions](#unresolved) concern the rules to use when
simulating historical executions.

## Language

| Term | What it means here | Watch out |
| --- | --- | --- |
| Market price | Price per unit reported by Kraken for a market trade. | Slippage changes the simulated execution price only. |
| Market volume | Quantity of the base asset traded. | A backtest can trade a different quantity. |
| Exact value | The numerical value Kraken reported or the mathematical result of a calculation. | `1.20` and `1.2` have the same value. Extra digits alone do not improve accuracy. |
| Exchange precision | The permitted price and volume increments for an asset pair at a given time. | The two increments can differ and can change over time. |
| Execution price | Price per unit at which a backtest buys or sells after slippage. | The proposed price must satisfy the applicable price increment before execution. |
| Execution volume | Quantity of the base asset bought or sold by the backtest. | Token quantities and USD amounts can have different precision. |
| Display rounding | Showing a value with fewer digits for readability. | The displayed value may be unsuitable for further calculation. |

## Flow

1. **Market trade captured** — Wave Walker preserved the price and
   volume Kraken reported for the pair at the trade's timestamp.
2. **Candle closed** — The trades in the interval determined the
   opening, high, low and closing prices and total volume.
3. **Indicator calculated** — The strategy used the result to
   evaluate whether to generate a signal.
4. **Proposed execution evaluated** — For a pending signal, the
   first available market trade supplied the reference price and
   execution time. The backtest checked the price after slippage
   and the proposed volume against the applicable increments.
5. **Signal executed** — A valid execution changed the portfolio
   balances and produced a backtest trade.

Any of these values can be displayed independently of execution.

## Rules

### Market history

- **Whenever** Kraken reports a trade → preserve its exact price
  and volume, even if the pair's permitted increments later change.
- **Whenever** trades form a candle → use the original trade prices
  for open, high, low and close. Sum the volumes exactly for that
  pair and interval.

### Strategy evaluation

- **Whenever** an indicator is calculated → retain the exact result
  for subsequent calculations and comparisons, including when
  processing resumes. Exchange increments do not limit indicators.
- **Whenever** an intermediate result has a non-terminating decimal
  expansion → preserve its value throughout subsequent calculations.
  For example, an average of `1/3` multiplied by three must give
  `1`. Reusing a displayed `0.33` would give `0.99` and could
  change a signal.

### Backtest execution

- **Whenever** a backtest evaluates a proposed trade → use the
  pair's price and volume increments in force at the first available
  trade's timestamp. The signal time and the date the backtest runs
  do not determine those increments.
- **Whenever** either proposed value violates its increment → prevent
  execution at those values. For example, a price of `10.03` violates
  a `0.05` increment even though both have two decimal places.
- **Whenever** rounding leaves a purchase with zero tokens → discard
  the pending signal without recording a trade, charging a fee or
  changing balances.
- **Whenever** a signal executes → apply the trading fee once and
  preserve the exact balances resulting from the executed amounts
  and fee. Retain any unspent USD.

For example, selling `0.00010 BTC` at `98,000 USD` per BTC yields
`9.80 USD` before fees. A 2% fee of `0.196 USD` leaves exactly
`9.604 USD` to credit, even if the display shows `9.60 USD`.

### Display and storage

- **Whenever** a value is displayed → choose meaningful decimal
  places for the quantity. Avoid adding digits that suggest Kraken
  reported more detail than it did. Keep the underlying value unchanged.
- **Whenever** a storage or processing optimization would change a
  required value → preserve numerical correctness even at the cost
  of efficiency.

## Aggregates

### Market trade

Preserves the reported price and volume for its asset pair and
market timestamp. A simulated execution cannot change this record.

### Candle

Preserves the prices and total volume derived from trades for one
asset pair and interval.

### Indicator calculation

Preserves the inputs, intermediate results and final value needed
to continue the calculation and evaluate signals exactly.

### Backtest

Keeps the portfolio balances, recorded backtest trade and pending
signal consistent. The portfolio belongs to the backtest and
accounts for the executed quantity, USD amount and fee together.

## Contexts

| Context | Owns | Supplies |
| --- | --- | --- |
| Market history | Reported trades and candles. | Candles for strategy evaluation and trades for execution. |
| Strategy evaluation | Indicators, comparisons and signal generation. | A trading intention. The backtest determines the execution price. |
| Backtest execution | Execution assumptions, pending signals, portfolio and backtest trades. | Simulated transactions and resulting balances. |

[Backtest execution](backtest-execution.md) defines signal timing,
trade selection and how the portfolio changes on execution.

## Unresolved

- How should a backtest proceed when the pair's historical price or
  volume increment is unavailable?
- When and how should a backtest round proposed prices, volumes and
  fees? If a proposal violates an increment, should the backtest
  adjust it or reject it?

## TODO

After [exact market history](../specs/exact-market-history.md) and
[exact trend signals](../specs/exact-trend-signals.md), these tasks remain.

- Look up historical price and volume increments at execution time.
- Resolve the [open questions](#unresolved) and enforce those rules
  before executing a trade.
- Preserve exact balances and unspent USD after applying each fee once.
- Review display rounding for prices, volumes, indicators and fees.
