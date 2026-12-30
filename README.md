# Wave Walker

Wave Walker imports public Kraken trades, builds price candles and moving averages,
and simulates trades from trend signals. See the [execution rules](docs/domains/backtest-execution.md)
for how simulated orders settle.

Keep the app on localhost. Import controls and backtest resets have no application
authentication yet. See the [engineering plan](docs/engineering-plan.md) before deployment.

## Set up a local checkout

Run commands from the repository root. Install Ruby 4.0.10 (see [.ruby-version](.ruby-version)),
a C build toolchain, PostgreSQL 19 with its client and development headers,
and libvips. Start Redis on localhost port 6379 for [Action Cable](config/cable.yml).

With the shared dotfiles checkout, put
`source ../dotfiles/nix_config/devenv/direnvrc wave-walker` in your local
`.envrc`, run `direnv allow`, then run `devenv-up` in Fish. This starts a
checkout-local PostgreSQL server and selects it through `PGHOST`.
Otherwise start PostgreSQL and use a local role that can create databases.
Rails parallel tests also need permission to disable foreign key triggers
when loading fixtures. Use an isolated local test cluster.

```sh
gem install bundler -v 4.0.3
bin/setup --skip-server
bin/dev
```

Setup installs missing gems, runs `bin/rails db:prepare` to initialize the databases
from `db/schema.rb` and `db/queue_schema.rb`, and clears logs and temporary files.
Run `bin/rails db:prepare` again after pulling migrations. Start with fresh
databases. Existing SQLite files are ignored. Scenic keeps the OHLC status
view in the Ruby schema. Leave financial columns as unconstrained `decimal`
so PostgreSQL preserves the reported scale.

Development uses `wave_walker_development` and `wave_walker_development_queue`.
Tests use `wave_walker_test`. For deployed environments set `DATABASE_URL`
and `QUEUE_DATABASE_URL` to separate PostgreSQL databases.

Open [Wave Walker](http://localhost:3000). In development, [Puma](config/puma.rb)
starts Solid Queue automatically. Run only `bin/dev`. Stop the server and workers
together with Ctrl-C.

## Import one pair

1. In a second terminal, fetch the USD pair catalog immediately. This calls
   Kraken's public API and requires internet access. No API key is needed.

   ```sh
   bin/rails runner 'CreateKrakenAssetPairsJob.perform_now'
   ```

2. Open [Asset pairs](http://localhost:3000/asset_pairs), click **Import Asset Pair**,
   select a pair and submit. Start with one recently listed pair to keep the
   historical download small.
3. Allow at least one five-minute scheduling cycle. Run this command twice a few
   minutes apart to check progress.

   ```sh
   bin/rails runner 'AssetPair.importing.each { |pair| puts [pair.name, pair.trade_cursor, pair.imported_until.utc].join(" ") }'
   ```

A cursor of `0` means no page has been saved yet. During backfill the timestamp
should advance toward the present. An unchanged cursor can be normal once the
pair catches up. Check `log/development.log` for `TradeImportJob` errors if it
stays at zero.

The [recurring schedule](config/recurring.yml) checks imports and schedules
candle generation every five minutes. It refreshes the catalog and schedules
backtests every four hours. A new import can take several cycles to show results.

See the [local recovery guide](docs/recovery.md) to retry failed jobs and rebuild
results on a restored backup.

## Run tests

For a quick check without contacting Kraken, run the hourly pipeline test.
It covers import, settlement, replay and recovery from an interrupted update.

```sh
bin/rails test test/integration/market_data_pipeline_test.rb
```

Run `bin/rails test` for the regular suite. Browser tests use headless Chrome
through Selenium and run separately with `bin/rails test:system`.

## Research references

- [rotki](https://github.com/rotki/rotki) — Compare how it imports exchange
  history, tracks asset balances and accounts for trading fees.
- [Freqtrade](https://github.com/freqtrade/freqtrade) — Compare how its
  backtests turn candle signals into simulated orders and handle exchange
  precision and fees.

Use the [backtest execution rules](docs/domains/backtest-execution.md) and
[numerical correctness rules](docs/domains/numerical-correctness.md) to
evaluate which approaches fit Wave Walker.
