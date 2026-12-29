# frozen_string_literal: true

require 'test_helper'

class BacktestSignalsTest < ActionDispatch::IntegrationTest
  test 'the chart labels signal candles without implying a fill' do
    pair = asset_pairs(:atomusd)
    candle = ohlcs(:atom20230101)
    SmoothedTrend.create!(asset_pair: pair, duration: 1.day, range_position: candle.range_position,
                          fast_smma: 12, slow_smma: 10, trend: :bullish, flip: true)

    get asset_pair_duration_chart_ticks_path(pair, 'P1D')

    assert_response :success
    marker = response.parsed_body.fetch('backtestTrades').sole
    assert_equal 'BUY signal', marker.fetch('text')
    assert_equal candle.range.end.to_i, marker.fetch('time')
  end
end
