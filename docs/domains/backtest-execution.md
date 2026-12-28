# Backtest execution

Wave Walker simulates trading decisions against historical market
trades, separating when a strategy generates a signal from when
the portfolio can execute it.

## Language

| Term | What it means here | Watch out |
| --- | --- | --- |
| Candle | A completed interval of historical market activity. | Its closing price determines indicators but does not determine the execution price. |
| Signal | The strategy's intention to buy or sell. | A signal does not guarantee execution. |
| Signal generation | The moment a signal becomes available after the candle closes and the processing delay elapses. | Measured in simulated historical time. |
| Processing delay | The elapsed time between candle closure and signal generation. | Independent of actual application processing time. |
| Pending signal | A signal awaiting its first eligible market trade. | A newer signal can replace it. |
| Market trade | A historical transaction reported by the exchange. | Supplies a price and timestamp for simulated execution. |
| First available trade | The earliest market trade strictly after signal generation for the same asset pair. | Exchange trade ID breaks timestamp ties. |
| Execution | The simulated purchase or sale of tokens. | Happens at the eligible market trade's timestamp. |
| Execution price | The historical market trade price adjusted for slippage. | Distinct from the candle closing price. |
| Backtest trade | A simulated transaction resulting from an executed signal. | Distinct from an actual exchange transaction. |
| Slippage | An adverse adjustment to the historical execution price. | Increases purchase prices and decreases sale prices. |
| Trading fee | The cost charged for executing a simulated transaction. | Applied once per execution. |
| Execution assumptions | The processing delay, slippage and trading fee used by a backtest. | Fixed throughout the backtest. |
| Portfolio | The USD and token balances belonging to a backtest. | Determines whether a signal can be acted upon. |
| Backtest | A simulation of a trading strategy against historical market activity under fixed execution assumptions. | Different assumptions produce separate backtests. |

## Flow

1. **Backtest started** — The initial portfolio and execution
   assumptions were established.

2. **Candle closed** — The historical market activity for the
   interval was complete.

3. **Signal generated** — The processing delay elapsed and the
   strategy produced a buy or sell intention.

4. **Previous signal superseded** — Any older pending signal was
   discarded.

5. **Signal became pending** — The portfolio could act on the
   signal and awaited an eligible market trade.

6. **Market trade occurred** — Historical market activity continued
   independently of the strategy.

7. **First available trade identified** — The earliest eligible
   market trade established the execution timestamp and reference
   price.

8. **Signal executed** — The execution price and trading fee were
   determined, the portfolio balances changed, and a backtest trade
   was recorded.

9. **Pending signal cleared** — The executed signal could no longer
   produce another backtest trade.

Candle closure, signal generation and market trading continued
throughout the backtest.

## Rules

### Signal generation

- **Whenever** a candle closes and the strategy produces a signal
  → add the configured processing delay to the candle closing time
  to determine when the signal becomes available.

- **Whenever** a signal has not yet become available
  → it cannot influence execution.

- **Whenever** the processing delay is zero
  → the signal becomes available at candle closure.

### Pending signals

- **Whenever** a new signal becomes available
  → discard any previous pending signal before evaluating the new
  signal.

- **Whenever** a new signal becomes available at exactly the same
  timestamp as a market trade eligible for an older pending signal
  → process the new signal first. The older signal is superseded
  and the new signal must wait for a strictly later trade.

- **Whenever** a buy signal becomes available while the portfolio
  holds USD and no tokens
  → the buy signal becomes pending.

- **Whenever** a sell signal becomes available while the portfolio
  holds tokens
  → the sell signal becomes pending.

- **Whenever** the portfolio already holds tokens and receives
  a buy signal
  → ignore the signal.

- **Whenever** the portfolio holds no tokens and receives
  a sell signal
  → ignore the signal.

- **Whenever** a signal is ignored
  → any previous pending signal remains superseded.

- **Whenever** no eligible market trade exists
  → retain the pending signal and leave portfolio balances unchanged.

- **Whenever** another candle closes without generating a new signal
  → retain the existing pending signal.

### Market trade eligibility

- **Whenever** a market trade occurs before or exactly at signal
  generation
  → exclude it from execution.

- **Whenever** a market trade occurs strictly after signal generation
  for the same asset pair
  → it is eligible for execution.

- **Whenever** several eligible market trades exist
  → select the earliest by market timestamp.

- **Whenever** multiple market trades share the earliest eligible
  timestamp
  → select the trade with the lowest exchange trade ID.

- **Whenever** a market trade is considered for execution
  → disregard its exchange-reported direction.

- **Whenever** the historical market trade volume is smaller than
  the intended simulated transaction
  → execute the entire transaction at the selected price.

### Execution

- **Whenever** the first available trade occurs
  → execute the pending signal immediately in simulated market time.

- **Whenever** execution occurs before the next candle closes
  → proceed without waiting for candle closure.

- **Whenever** a buy signal executes
  → increase the historical market price by the configured slippage.

- **Whenever** a sell signal executes
  → decrease the historical market price by the configured slippage.

- **Whenever** rounding leaves a purchase too small to acquire any tokens
  → discard the pending signal without executing a trade or charging a fee.

- **Whenever** a signal executes
  → apply the trading fee exactly once.

- **Whenever** a signal executes
  → update portfolio balances, record the backtest trade and clear
  the pending signal together.

- **Whenever** a signal has already executed
  → it cannot execute again.

### Historical processing

- **Whenever** historical market activity is processed
  → evaluate signals and market trades in chronological order.

- **Whenever** additional historical trades become available
  → evaluate them against any pending signal.

- **Whenever** historical processing resumes
  → preserve the portfolio, execution assumptions, pending signal
  and completed backtest trades.

- **Whenever** future market activity becomes available
  → previously completed executions remain unchanged.

### Execution assumptions

- **Whenever** a backtest starts
  → establish its processing delay, slippage and trading fee using
  the shared defaults or explicitly selected values. The shared
  defaults are a 5-second processing delay, 2% slippage and a 2%
  trading fee.

- **Whenever** a backtest is running
  → its execution assumptions remain fixed.

- **Whenever** execution assumptions change
  → start a fresh backtest.

- **Whenever** identical market history is processed under identical
  execution assumptions
  → the same signals, executions and portfolio balances must result.

## Aggregates

### Backtest

Protects: Only the latest actionable signal can execute, at most
once, against the first eligible historical market trade under
fixed execution assumptions.

Contains: Execution assumptions, portfolio, pending signal and
backtest trades.

Emits: Backtest started, signal became pending, previous signal
superseded, signal executed, pending signal cleared.

### Portfolio

The portfolio belongs to the backtest and protects its accounting
rules within that boundary.

Protects: A transaction cannot spend unavailable USD, sell unavailable
tokens or charge the same trading fee twice.

Contains: USD balance and token balance.

Changes together with: The corresponding backtest trade and pending
signal.

The portfolio has no independent lifecycle outside its backtest.

## Contexts

### Market history

Owns: Market trades and candles.

At the border: A trade represents an actual historical exchange
transaction.

Relationship: Supplies chronological market activity to strategy
evaluation and backtest execution. Market history exists independently
of any backtest.

### Strategy evaluation

Owns: Indicators, trends and signal generation.

At the border: A signal expresses a trading intention. It contains
no guarantee that execution is possible.

Relationship: Consumes completed candles and supplies signals to
backtest execution. It does not determine the execution price.

### Backtest execution

Owns: Backtest, execution assumptions, pending signals, portfolio
and backtest trades.

At the border: A trade represents a simulated portfolio transaction
derived from a historical market trade.

Relationship: Consumes signals from strategy evaluation and market
trades from market history. Applies its own execution assumptions
without changing either source.
