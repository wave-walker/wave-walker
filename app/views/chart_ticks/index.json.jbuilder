# frozen_string_literal: true

trend_colors = {
  'bearish' => '#1700FF',
  'bullish' => '#BEFF00',
  'neutral' => '#808080'
}.freeze

json.candles do
  json.array!(@ohlcs) do |ohlc|
    json.extract! ohlc, :open, :high, :low, :close
    json.time ohlc.range.end.to_i
  end
end

json.volumes do
  json.array!(@ohlcs) do |ohlc|
    json.value ohlc.volume.to_f
    json.time ohlc.range.end.to_i
    json.color ohlc.open < ohlc.close ? :green : :red
  end
end

trends = @ohlcs.filter_map(&:smoothed_trend)

json.fastTrends do
  json.array!(trends) do |trend|
    json.value trend.fast_smma
    json.color trend_colors.fetch(trend.trend)
    json.time trend.range.end.to_i
  end
end

json.slowTrends do
  json.array!(trends) do |trend|
    json.value trend.slow_smma
    json.color trend_colors.fetch(trend.trend)
    json.time trend.range.end.to_i
  end
end

json.backtestTrades do
  json.array!(@ohlcs.select { it.smoothed_trend&.signal? }) do |candle|
    buy = candle.smoothed_trend.bullish?
    json.value candle.close.to_f
    json.time candle.range.end.to_i
    json.position(buy ? :belowBar : :aboveBar)
    json.color(buy ? :green : :red)
    json.shape(buy ? :arrowUp : :arrowDown)
    json.text(buy ? 'BUY signal' : 'SELL signal')
  end
end

json.meta do
  json.nextRangePosition @ohlcs.any? ? @ohlcs.first.range_position - 1 : nil
end
