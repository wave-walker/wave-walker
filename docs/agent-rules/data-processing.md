# Data processing

- Expect historical market data to span millions of rows. Read only the columns needed and process records in bounded batches.
- Prefer bulk inserts or upserts for large writes. Bound each statement by both row count and the number of values per row to keep SQL size and bind counts manageable.
- Account for validations and callbacks skipped by bulk writes. Enforce required invariants when building records or through database constraints.
- Scope calculations and progress to the asset pair and duration where applicable. For time-dependent calculations, ensure batches and records within them follow chronological order. Do not assume insertion order matches market time.
- Carry calculation state across batches. For example, the first trend in a batch needs the previous trend to determine whether a flip occurred.
- Resume incremental work from the last successfully processed position. Keep progress updates and corresponding writes in the same transaction so a failure cannot advance progress past unwritten data.
- Test empty and incomplete inputs, repeated runs, and transitions at batch boundaries. Use a small batch size to verify that splitting the same input across batches preserves the result.
