# Exact market history

Preserve Kraken's reported trade prices and volumes through import,
storage and candle generation using the existing market data pipeline.

## Job story

When I inspect historical candles for an asset pair
I want their prices and volumes to reflect exactly what Kraken reported
So I can trust the market history that drives my strategy calculations.

## Acceptance criteria

- [ ] Given Kraken reports two trades at prices 100000.00000000001
      and 100000.00000000002 with respective volumes
      0.12345678901234567 and 0.23456789012345678, when I import
      the trades and reload them, then both prices and volumes
      retain their exact numerical values.
- [ ] Given those trades occur in chronological order within the
      same hourly interval, when the candle is generated and
      reloaded, then its open and low are 100000.00000000001,
      its close and high are 100000.00000000002, and its volume
      is exactly 0.35802467913580245.
- [ ] Given that candle is followed by an empty hourly interval,
      when candle generation resumes in a separate batch, then
      all four prices of the empty candle equal the previous
      exact close and its volume is zero.
- [ ] Given imported trades and generated candles, when the asset
      pair's permitted price or volume precision changes, then
      historical trade values remain unchanged and regenerating
      the candles produces identical numerical results.
- [ ] Given an import page repeats a previously imported trade,
      when processing resumes, then the original trade remains
      unchanged and its volume contributes only once to the candle.
- [ ] Given the examples above, when the focused Minitest suite
      runs, then it verifies exact numerical equality after
      persistence and across processing boundaries using stubbed
      Kraken responses.

## Where to look

Paths as of `9b6d665`. Where the code was, not what to build.

- `docs/domains/numerical-correctness.md` — defines the market
  history preservation rules.
- `lib/kraken.rb` — receives reported trade prices and volumes
  from Kraken.
- `app/models/asset_pair.rb` — persists imported trades and advances
  the import cursor together.
- `db/structure.sql` — shows the current SQLite representation
  of trade and candle values.
- `app/services/ohlc_service.rb` — derives candle prices and total
  volume from persisted trades.
- `test/integration/market_data_pipeline_test.rb` — exercises the
  pipeline from stubbed Kraken responses through persisted candles.
  Run `bin/rails test test/integration/market_data_pipeline_test.rb`.
