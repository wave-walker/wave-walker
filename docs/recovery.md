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
before enabling it again. Leave the saved cursor intact. A two-page interruption
normally resumes automatically.

Refresh Asset pairs after five minutes for imports and candles, or four hours
for backtests. Compare the latest trade with candle, trend and backtest progress
for each timeframe. Candles require import coverage ten seconds beyond close.
Trends need 28 candles to warm up. A pending signal can wait for a trade
strictly after close plus five seconds. If progress stalls with enough input,
check failures and worker output again.

## Restore a development snapshot

Stop `bin/dev` with Ctrl-C and leave workers stopped. Use Bash from the project
root with the SQLite CLI installed. Run these blocks in the same shell and
stop on any error. This drill covers the primary database only. It leaves
the queue, cache and cable databases alone. Save a separate durable copy of
the backup outside the temporary directory for longer retention.

```bash
d=$(mktemp -d)
sqlite3 -readonly storage/development.sqlite3 ".backup $d/backup.sqlite3"
sqlite3 "$d/rebuilt.sqlite3" ".restore $d/backup.sqlite3" \
  'PRAGMA integrity_check' 'PRAGMA foreign_key_check' \
  "SELECT name, count(*) FROM asset_pairs JOIN backtest_trades
   ON asset_pairs.id = backtest_trades.asset_pair_id
   WHERE iso8601_duration = 'PT4H' GROUP BY name"
```

Expect `ok` and no foreign key violations before the pair list. If either
check fails, stop and try an earlier backup. Choose a pair from the list
and substitute its name for ACTUSD in both blocks below.

## Regenerate one four-hour history

Run only on the fresh restore. The guard checks the actual SQLite connection
before deleting derived rows. The transaction preserves raw trades and the
import cursor and rebuilds from the first trade. Candle generation runs inline
to avoid scheduling analysis on the development queue.

```bash
cat > "$d/rebuild.rb" <<'RUBY'
abort unless Rails.env.development?
db = ApplicationRecord.connection
path = db.select_rows("PRAGMA database_list").find { |_, name, _| name == "main" }.last
abort path unless File.identical?(path, ENV.fetch("RESTORE")) &&
                  !File.identical?(path, Rails.root.join("storage/development.sqlite3"))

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
RESTORE="$d/rebuilt.sqlite3" DATABASE_URL="sqlite3:$d/rebuilt.sqlite3" \
  PAIR=ACTUSD bin/rails runner "$d/rebuild.rb"
```

## Compare with the untouched snapshot

Compare ordered values including execution times, fees, balances, pending
signals and processing positions. Only write timestamps are excluded.

```bash
for table in ohlcs smoothed_moving_averages smoothed_trends backtest_trades backtests; do
  columns=$(sqlite3 -init /dev/null -list "$d/backup.sqlite3" "SELECT group_concat(name) FROM pragma_table_info('$table') WHERE name NOT IN ('created_at','updated_at')")
  for version in backup rebuilt; do
    sqlite3 -init /dev/null -readonly -quote "$d/$version.sqlite3" "SELECT $columns FROM $table WHERE asset_pair_id=(SELECT id FROM asset_pairs WHERE name='ACTUSD') AND iso8601_duration='PT4H' ORDER BY $columns" > "$d/$version.$table"
  done
  wc -l "$d/"*."$table"
  diff -u "$d/backup.$table" "$d/rebuilt.$table" || echo "Review $table"
done
sqlite3 -readonly "$d/rebuilt.sqlite3" 'PRAGMA integrity_check' 'PRAGMA foreign_key_check'
bin/rails test test/integration/market_data_pipeline_test.rb
```

Expect matching counts, silent diffs, `ok`, no foreign key violations and
passing tests for settlement, replay, interrupted progress and late trades.
For a difference, inspect the earliest changed position. Check whether the
snapshot lagged the cursor, compare trades by market time then ID, and trace
changed candles through averages, flips and fee-adjusted settlements.
Keep both files until every difference is explained. Repeat from a fresh restore
if needed. Leave the original database in place and restart with `bin/dev`.

On 2026-12-30 the ACTUSD rehearsal matched all 4,212 candles, 16,764 averages,
4,185 trends, 66 simulated trades and the backtest row. At position 124904
the portfolio held $125.66138 and zero tokens with no pending signal.
