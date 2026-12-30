# Local recovery

## Retry a failed job

Keep development private. [Mission Control](http://localhost:3000/jobs) has
HTTP basic authentication disabled. With `bin/dev` running, open failed jobs,
match the arguments to the pair and timeframe on [Asset pairs](http://localhost:3000/asset_pairs)
and look up the job ID in `log/development.log`. Fix the cause and check for
running or scheduled work before retrying one failed job in Mission Control.
Avoid retrying a global reset, which clears backtests for every pair.

Trade imports retry rate limits after 15 seconds for up to ten attempts.
An invalid Kraken pair disables import. Check the listing and exchange name
before enabling it again. Leave the saved cursor intact. A page-limit interruption
normally resumes automatically.

Refresh Asset pairs after five minutes for imports and candles, or four hours
for backtests. Compare the latest trade with candle, trend and backtest progress
for each timeframe. Candles require import coverage ten seconds beyond close.
Trends need 28 candles to warm up. A pending signal can wait for a trade
strictly after close plus five seconds. If progress stalls with enough input,
check failures and worker output again.

## Restore a development snapshot

Stop `bin/dev` with Ctrl-C and leave workers stopped. Use Bash from the project
root with PostgreSQL client tools installed. Run these blocks in the same shell
and stop on any error. The drill uses two fresh copies of the primary database
and leaves the queue alone. Save the dump outside the temporary directory
for longer retention.

```bash
d=$(mktemp -d)
backup="wave_walker_backup_$$"
rebuilt="wave_walker_rebuilt_$$"
pg_dump -Fc -f "$d/backup.dump" wave_walker_development
for database in "$backup" "$rebuilt"; do
  createdb "$database" && pg_restore --exit-on-error --no-owner -d "$database" "$d/backup.dump" || break
done
psql -X -d "$rebuilt" -c "SELECT name, count(*) FROM asset_pairs JOIN backtest_trades
   ON asset_pairs.id = backtest_trades.asset_pair_id
   WHERE iso8601_duration = 'PT4H' GROUP BY name"
```

Choose a pair from the list
and substitute its name for ACTUSD in both blocks below.

## Regenerate one four-hour history

Run only on the fresh restore. The guard checks the connected PostgreSQL database
before deleting derived rows. The transaction preserves raw trades and the
import cursor and rebuilds from the first trade. Candle generation runs inline
to avoid scheduling analysis on the development queue.

```bash
cat > "$d/rebuild.rb" <<'RUBY'
abort unless Rails.env.development?
db = ApplicationRecord.connection
abort unless db.current_database == ENV.fetch("RESTORE") &&
             db.current_database.match?(/\Awave_walker_rebuilt_\d+\z/)

pair = AssetPair.find_by!(name: ENV.fetch("PAIR"))
abort unless pair.trades.exists?
duration = 4.hours
key = { asset_pair_id: pair.id, iso8601_duration: duration.iso8601 }
ApplicationRecord.transaction do
  [BacktestTrade, Backtest, SmoothedTrend, SmoothedMovingAverage, Ohlc].each do |model|
    model.where(key).delete_all
  end
  backtest = Backtest.create!(**key)
  OhlcRangesEnumerator.call(asset_pair: pair, duration:).each do |ranges, cursor|
    OhlcService.call(asset_pair: pair, ranges:)
  end
  OhlcAnalyzeJob.perform_now(asset_pair: pair, duration:)
  BacktestJob.perform_now(backtest)
  puts backtest.reload.attributes
end
RUBY
RESTORE="$rebuilt" DATABASE_URL="postgresql:///$rebuilt" \
  PAIR=ACTUSD bin/rails runner "$d/rebuild.rb"
```

## Compare with the untouched snapshot

Compare ordered values including execution times, fees, balances, pending
signals and processing positions. Only write timestamps are excluded.

```bash
for table in ohlcs smoothed_moving_averages smoothed_trends backtest_trades backtests; do
  for version in backup rebuilt; do
    psql -X -At -v ON_ERROR_STOP=1 -d "${!version}" -c "
      SELECT to_jsonb(t) - 'created_at' - 'updated_at' AS row_data FROM $table t
      WHERE asset_pair_id=(SELECT id FROM asset_pairs WHERE name='ACTUSD')
        AND iso8601_duration='PT4H' ORDER BY row_data" > "$d/$version.$table"
  done
  wc -l "$d/"*."$table"
  diff -u "$d/backup.$table" "$d/rebuilt.$table" || echo "Review $table"
done
bin/rails test test/integration/market_data_pipeline_test.rb
```

Expect matching counts, silent diffs and
passing tests for settlement, replay, interrupted progress and late trades.
For a difference, inspect the earliest changed position. Check whether the
snapshot lagged the cursor, compare trades by market time then ID, and trace
changed candles through averages, flips and fee-adjusted settlements.
Keep both databases until every difference is explained. Repeat from a fresh restore
if needed. Leave the original database in place and restart with `bin/dev`.

On 2026-12-30 the SQLite ACTUSD rehearsal matched all 4,212 candles, 16,764 averages,
4,185 trends, 66 simulated trades and the backtest row. At position 124904
the portfolio held $125.66138 and zero tokens with no pending signal.
