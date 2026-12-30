SELECT
  asset_pair_id,
  iso8601_duration,
  MAX(range_position) AS latest_range_position
FROM ohlcs
GROUP BY asset_pair_id, iso8601_duration
