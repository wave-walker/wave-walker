# Trade import order during a backfill

Development Rails runner at 53ffc0c with local changes. All database writes rolled back.

**Starting state** — NEWUSD (1) had no trades. LIVEUSD (2) had trade 1 at Unix second 123. Both were enabled.

**Input** — `TradeImportJob.perform_now` with synthetic Kraken pages.

## What happened

```
TradeImportJob
  |-- NEWUSD since 0    -> 1,000 trades
  |-- NEWUSD since "1"  -> 1,000 trades
  |-- NEWUSD since "2"  -> 1 trade
  `-- LIVEUSD since 123 -> 1 trade
```

## Ledger

| Step | Where | Evidence |
| --- | --- | --- |
| Five-minute schedule | config/recurring.yml:6 | read |
| Direct invocation with nested iteration | app/jobs/trade_import_job.rb:12 | ran |
| Restricted importing scope to IDs 1 and 2 | app/models/asset_pair.rb:9 | stubbed |
| Four requests in the order above | app/enumerators/kraken_trades_enumerator.rb:40 | ran |
| Synthetic responses replacing HTTP | lib/kraken.rb:25 | stubbed |
| Final trade counts of 2,001 and 2 | app/jobs/trade_import_job.rb:31 | ran |

## Surprises

A single concurrency key covers all pairs. While held, it causes conflicting enqueues to be discarded (read in app/jobs/trade_import_job.rb:10 and Solid Queue 1.7.2).

## Holes

Direct execution bypassed Solid Queue scheduling and contention. No live exchange traffic, production timing, or downstream OHLC jobs were tested.
