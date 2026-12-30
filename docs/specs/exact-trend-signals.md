# Exact trend signals

Calculate smoothed moving averages exactly from stored candles and use
them to generate signals on the existing chart, including after
processing resumes.

## Job story

When I inspect a chart where the moving averages nearly coincide
I want to know whether the strategy actually detected a trend change
So I can trust the signal when evaluating the strategy.

## Acceptance criteria

- [ ] Given an asset pair with two cost decimals and 27 consecutive
      hourly candles with high and low both equal to 1.006, when the
      next candle closes with high and low both equal to 1.007, then
      the chart shows a BUY signal on that candle.
- [ ] Given that history, when the following candle closes with high
      and low both equal to 1.0051, then the chart shows a SELL signal
      on that candle because the trend becomes neutral.
- [ ] Given the same candle history, when the pair's cost precision
      changes and the indicators are calculated afresh, then the
      moving averages, trends and signals remain identical.
- [ ] Given an indicator calculation with a non-terminating decimal
      result, when processing resumes from saved progress, then all
      four moving averages retain their exact mathematical values
      and produce the same trends and signals as uninterrupted
      processing.
- [ ] Given previously processed candles, when processing runs again
      without new candles, then existing results remain unchanged
      and no duplicate signals appear.
- [ ] Given the examples above, when the focused Minitest suite runs,
      then it verifies exact indicator values after reload and the
      resulting chart markers without numerical tolerances for
      indicator calculations.

## Where to look

Paths as of `9b6d665`. Where the code was, not what to build.

- `docs/domains/numerical-correctness.md` — defines exact indicator
  arithmetic and the boundary between calculation and display.
- `app/models/smoothed_moving_average.rb` — rounds the initial average
  and resumes calculations from persisted values.
- `app/models/smoothed_trend/bulk_builder.rb` — compares all four
  averages and detects trend changes.
- `app/views/chart_ticks/index.json.jbuilder` — exposes trend colors
  and signal markers to the existing chart.
- `test/models/smoothed_moving_average_test.rb` — currently requires
  seed rounding. Run `bin/rails test test/models/smoothed_moving_average_test.rb`.
- `test/integration/backtest_signals_test.rb` — checks chart marker
  labels and timestamps. Run `bin/rails test test/integration/backtest_signals_test.rb`.
