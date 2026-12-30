# Reproducible trend signals

Calculate smoothed moving averages from stored candles using the
[18-decimal rounding rule](../domains/numerical-correctness.md#strategy-evaluation).
The chart must show the same signals regardless of when processing pauses.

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
- [ ] Given a pair with a price tick of `0.01` and 27 hourly candles
      with high and low both `100.00`, when the next candle has high
      and low both `100.01`, then the chart shows a BUY signal even
      though the fast and slow averages differ by less than one tick.
- [ ] Given the same candle history, when the pair's price, cost or
      volume precision changes and the indicators are recalculated,
      then the moving averages, trends and signals remain identical.
- [ ] Given an initial mean of `1/3`, when the seed is saved and
      reloaded, then its value is `0.333333333333333333`. An exact
      halfway result of `1.0000000000000000005` rounds to
      `1.000000000000000001`.
- [ ] Given the first example, when processing stops after candle 28
      and resumes from the stored averages for candle 29, then all four
      averages match the table below. Uninterrupted processing produces
      the same values, trends and chart markers.
- [ ] Given previously processed candles, when processing runs again
      without new candles, then existing results remain unchanged
      and no duplicate signals appear.
- [ ] Given the examples above, when the focused Minitest suite runs,
      then model tests compare reloaded decimals without tolerances
      and verify bullish and neutral signals. Existing chart tests
      cover marker rendering.

## Expected values

Each row identifies an interval in hours. Candle 29 uses the rounded
value from candle 28. Trailing zeros show the calculation scale.

| Interval | Candle 28 (BUY) | Candle 29 (SELL) |
| ---: | ---: | ---: |
| 16 | 1.006062500000000000 | 1.006002343750000000 |
| 19 | 1.006052631578947368 | 1.006002493074792243 |
| 25 | 1.006040000000000000 | 1.006002400000000000 |
| 28 | 1.006035714285714286 | 1.006002295918367347 |

## Where to look

- `app/models/smoothed_moving_average.rb` — calculates the seed and
  subsequent averages and resumes from stored progress.
- `app/models/smoothed_trend/bulk_query.rb` — loads the four averages
  for each candle.
- `app/models/smoothed_trend/bulk_builder.rb` — compares the averages
  and detects trend changes.
- `app/views/chart_ticks/index.json.jbuilder` — exposes trend colors
  and signal markers to the chart.

Run the focused tests with

```sh
bin/rails test test/models/smoothed_moving_average_test.rb \
  test/models/smoothed_trend_test.rb
```
