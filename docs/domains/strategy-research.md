# Strategy research

Wave Walker develops, combines and evaluates trading strategies
against historical market activity under reproducible conditions.

## Language

| Term | What it means here | Watch out |
| --- | --- | --- |
| Indicator | A measurement calculated from available market history. | An indicator alone makes no trading decision. |
| Strategy | A trading idea expressed through repeatable decision rules. | Can be independent or combined. |
| Strategy version | A fixed definition of a strategy and its behavior. | Changing the rules creates a new version. |
| Parameters | Values configuring a strategy version. | Different parameters produce different candidates. |
| Candidate | One strategy version with fixed parameters. | The unit being evaluated. |
| Signal | An intention to buy or sell. | Execution remains uncertain. |
| Strategy combination | A strategy deriving decisions from other strategies. | Its combination rules are explicit. |
| Risk policy | Rules limiting exposure and potential losses. | Can prevent an otherwise valid purchase. |
| Allocation | The amount of available capital assigned to a position or strategy. | Cannot exceed available capital. |
| Experiment | A research question evaluated through comparable backtests. | Can contain many backtests. |
| Market history snapshot | The fixed historical market data available to an experiment. | Later imports cannot silently change it. |
| Execution scenario | Fixed assumptions about fees, slippage, delays and fills. | Different scenarios produce separate backtests. |
| Backtest | One simulation of a candidate under fixed conditions. | Belongs to an experiment. |
| Benchmark | A reference investment evaluated over the same period. | Examples include holding USD and buying and holding an asset. |
| Equity | Cash plus the current market value of holdings. | Includes unrealized gains and losses. |
| Drawdown | The decline in equity from a preceding peak. | Can occur while positions remain open. |
| Development period | Historical data available for strategy development. | Results can influence strategy design. |
| Validation period | Later history used to compare candidates. | Repeated selection can overfit this period. |
| Holdout period | Reserved history for evaluating a frozen candidate. | Once inspected, it is no longer unseen. |
| Evaluation | Performance measurements derived from a completed backtest. | Includes costs, risk and benchmark comparisons. |

## Flow

1. **Research question defined** — The expected advantage of a
   strategy or combination was described.

2. **Strategy version defined** — The trading rules and their
   required indicators were fixed.

3. **Candidates prepared** — Strategy versions, parameters and
   combination rules were selected.

4. **Experiment defined** — Market history, periods, starting
   capital, execution scenarios and benchmarks were established.

5. **Market history verified** — Required historical coverage
   and indicator warm-up data were available.

6. **Backtest started** — An independent portfolio was established
   under fixed execution assumptions.

7. **Market information became available** — Completed candles
   and eligible historical trades advanced simulated time.

8. **Strategies evaluated** — Each strategy produced its decision
   using information available at that moment.

9. **Combined decision determined** — The combination rules
   resolved the participating strategies' decisions.

10. **Trading decision evaluated** — Risk and allocation rules
    determined whether the decision could proceed.

11. **Signal executed or rejected** — The execution rules
    determined the outcome and the reason was recorded.

12. **Portfolio valued** — Cash, holdings and equity were measured.

13. **Backtest completed** — The evaluation period ended and
    remaining holdings were valued.

14. **Performance evaluated** — Returns, costs, risks and
    benchmark differences were calculated.

15. **Candidates compared** — Comparable results were examined
    across periods, markets and execution scenarios.

16. **Candidate selected** — A candidate was frozen for
    independent evaluation.

17. **Holdout evaluated** — The selected candidate was assessed
    against previously reserved market history.

18. **Research conclusion recorded** — The original research
    question was supported, rejected or remained inconclusive.

Steps 7 through 12 repeat throughout each backtest.

## Rules

### Strategy definition

- Whenever strategy behavior changes → create a new strategy version.
- Whenever parameters change → create a distinct candidate.
- Whenever a strategy is evaluated → expose only market information
  already available in simulated time.
- Whenever required indicators are unavailable → record that the
  strategy is not ready and prevent premature trading.
- Whenever indicator warm-up is required → permit earlier history
  for calculation and exclude it from measured performance.
- Whenever identical strategy inputs and state are replayed →
  produce identical decisions.
- Whenever a strategy generates a decision → preserve its reason
  and supporting indicator values.

### Strategy combinations

- Whenever strategies are combined → fix their versions,
  parameters and combination rules.
- Whenever a combination contains itself directly or indirectly
  → reject the combination.
- Whenever confirmation is required → buy only when all required
  strategies recommend buying.
- Whenever the confirmation combination receives a sell
  recommendation from any required strategy → recommend selling.
- Whenever voting is used → apply the declared threshold and
  conflict resolution rule.
- Whenever market conditions select a strategy → determine those
  conditions exclusively from information already available.
- Whenever strategies receive separate capital allocations →
  prevent their combined allocations from exceeding available capital.
- Whenever a combined decision is made → retain the individual
  decisions and the reason for the combined outcome.
- Whenever no new signal is produced → preserve pending signals
  according to the existing execution rules.

### Experiment definition

- Whenever an experiment begins → freeze its research question,
  candidates, market history, periods, initial capital, execution
  scenarios, benchmarks and evaluation criteria.
- Whenever a frozen experiment definition changes → create a
  separate experiment.
- Whenever candidates are compared directly → use identical
  market history, evaluation dates, initial capital and execution
  assumptions.
- Whenever the effect of execution costs is investigated → run
  the same candidate under separately identified scenarios.
- Whenever market history is incomplete → identify affected
  periods and prevent misleading comparisons.
- Whenever an interval contains no trades → distinguish genuine
  inactivity from missing market history.
- Whenever a candidate fails → preserve the failure and its reason
  in the experiment.

### Backtest execution

The existing [backtest execution](backtest-execution.md) and
[numerical correctness](numerical-correctness.md) domains determine
execution timing, settlement and accounting.

- Whenever a backtest starts → establish an independent portfolio
  with fixed assumptions.
- Whenever a risk policy blocks a decision → record the rejected
  decision and its reason.
- Whenever capital is allocated → prevent spending unavailable
  cash or selling unavailable holdings.
- Whenever execution occurs → retain the originating strategy
  decision, market reference price, execution price, quantity,
  fee and resulting balances.
- Whenever processing resumes → restore strategy state, portfolio,
  pending signals and simulation progress consistently.
- Whenever a completed backtest is replayed with identical inputs
  → reproduce its decisions, trades, balances and evaluation.
- Whenever the evaluation period ends → value remaining holdings
  using the last available market price and identify them as open.
- Whenever no eligible trade exists before the evaluation ends →
  record the unexecuted intention without using later history.

### Performance evaluation

- Whenever equity is measured → add cash and the market value of
  all holdings using prices available at that moment.
- Whenever equity reaches a new peak → establish the reference
  for subsequent drawdown.
- Whenever performance is reported → distinguish realized and
  unrealized gains and losses.
- Whenever execution costs are reported → separate fees and
  adverse execution price differences.
- Whenever gross and net performance are compared → identify
  whether the comparison uses a separate zero-cost simulation
  or adjustments to the same executions.
- Whenever strategies are compared → include cash and buy-and-hold
  benchmarks over the same evaluation period.
- Whenever a benchmark trades → apply the corresponding execution
  scenario consistently.
- Whenever performance metrics are calculated → use a declared
  valuation frequency and calculation convention.
- Whenever a metric has insufficient observations or an undefined
  denominator → report it as unavailable.
- Whenever no trading occurs → report the inactivity explicitly.
- Whenever results are ranked → retain the underlying measurements
  and the declared ranking criteria.

### Research validity

- Whenever historical periods are divided → preserve chronological
  order between development, validation and holdout periods.
- Whenever parameters are optimized → restrict optimization to
  the permitted development history.
- Whenever a candidate is selected → freeze its definition before
  revealing holdout results.
- Whenever holdout results influence a new strategy revision →
  consider that history part of development for future evaluations.
- Whenever many candidates are evaluated → preserve all attempted
  candidates and their outcomes.
- Whenever a strategy is tested for future information leakage →
  compare earlier decisions with decisions produced after removing
  subsequent market history.
- Whenever a walk-forward evaluation is performed → allow each
  selection to use only history preceding its evaluation window.
- Whenever evidence is insufficient → allow an inconclusive
  research conclusion.

## Aggregates

An aggregate is the part of the domain responsible for keeping
a particular set of rules consistent.

### Strategy version

Protects the reproducibility of a trading idea.

Contains trading rules, required indicators, parameter definitions
and any component strategies and combination rules.

Emits strategy version defined.

### Experiment

Protects the fairness and reproducibility of comparisons.

Contains the research question, fixed candidates, market history
references, evaluation periods, execution scenarios, benchmarks,
selection criteria and research conclusion.

Emits research question defined, candidates prepared, experiment
defined, candidates compared, candidate selected, holdout evaluated
and research conclusion recorded.

### Market history snapshot

Protects the identity and historical coverage of the information
used by an experiment.

Contains asset pairs, historical coverage, data identity and
known gaps.

Emits market history verified and market information became available.

### Strategy evaluation

Protects chronological decision-making and the reproducibility
of combined decisions.

Contains the candidate's evaluation state, available indicator
values, component decisions and decision reasons.

Emits strategies evaluated and combined decision determined.

### Backtest

Protects the consistency of simulated trading under fixed
execution assumptions.

Contains simulation progress, portfolio, risk and allocation
rules, pending signals, executed trades, rejected decisions
and equity history.

Emits backtest started, trading decision evaluated, signal
executed or rejected, portfolio valued and backtest completed.

### Performance evaluation

Protects the consistent interpretation of completed backtests.

Contains measurement conventions, return and risk measurements,
cost breakdowns and benchmark comparisons.

Emits performance evaluated.

## Contexts

### Market history

Owns historical market trades, candles and market history snapshots.

Supplies chronological market information to strategy evaluation
and backtest execution.

### Strategy development

Owns strategy definitions, versions, parameters and combinations.

Supplies reproducible candidates to experiments.

### Strategy evaluation

Owns indicator calculations, strategy state and trading decisions.

A signal represents an intention. Backtest execution determines
whether that intention becomes a simulated trade.

### Backtest execution

Owns simulated time, risk checks, allocation, portfolio accounting,
pending signals and simulated trades.

Supplies the trade ledger and equity history to performance evaluation.

### Performance evaluation

Owns measurements, benchmarks and performance comparisons.

A profitable backtest describes a historical outcome. Research
determines whether that outcome supports the original hypothesis.

### Strategy research

Owns experiments, candidate selection, historical period separation
and research conclusions.

Uses the other contexts to evaluate trading ideas without changing
the underlying market history or completed simulation outcomes.

## Unresolved

- Should the first implementation simulate one asset pair at a
  time or multiple pairs sharing a portfolio?
- Which combination rules should be supported first?
- Should strategies express persistent desired positions or
  individual buy and sell intentions?
- Which execution assumptions best represent the intended Kraken
  trading account and expected order sizes?
- Which risk limits and position-sizing rules should be supported?
- What minimum evidence should be required before a strategy
  becomes eligible for forward testing?
