# frozen_string_literal: true

require 'test_helper'

class BacktestServiceTest < ActiveSupport::TestCase
  test 'does not charge a fee when the budget cannot buy a single lot' do
    backtest = backtests(:atom)
    backtest.update!(usd_volume: 1)
    ohlc = ohlcs(:atom20230101)
    ohlc.close = 2_000_000
    market_trade(ohlc, 2_000_000)
    trend = SmoothedTrend.new(trend: :bullish, flip: true, range_position: ohlc.range_position, ohlc:)

    BacktestService.call(backtest:, smoothed_trends: [trend])

    assert_empty backtest.reload.backtest_trades
    assert_equal 1, backtest.usd_volume
    assert_nil backtest.pending_signal_position
  end

  test 'keeps unspent USD across repeated bullish flips and a complete sale' do
    backtest = backtests(:atom)
    backtest.update!(usd_volume: 100)
    backtest.asset_pair.update!(lot_decimals: 2)
    first = ohlcs(:atom20221201)
    second = ohlcs(:atom20221202)
    third = ohlcs(:atom20221203)
    trends = [first, second, third].map do |ohlc|
      ohlc.update!(close: 100)
      market_trade(ohlc, 100)
      SmoothedTrend.new(trend: :bullish, flip: true, range_position: ohlc.range_position, ohlc:)
    end
    trends.last.trend = :neutral
    trends << trends.last

    BacktestService.call(backtest:, smoothed_trends: trends)
    trades = backtest.reload.backtest_trades.reorder(:range_position)

    assert_equal %w[buy sell], trades.map(&:action)
    assert_equal ['0.96'.to_d, '0.96'.to_d], trades.map(&:volume)
    assert_equal [2, '1.8816'.to_d], trades.map(&:fee)
    assert_equal '92.2784'.to_d, backtest.usd_volume
    assert_equal 0, backtest.token_volume
  end

  test 'credits net USD for a small BTC sale and records all tokens sold' do
    pair = asset_pairs(:btcusd)
    backtest = pair.backtests.create!(duration: 1.day)
    backtest.update!(usd_volume: 0, token_volume: '0.00010')
    ohlc = ohlcs(:atom20230101).dup
    ohlc.update!(asset_pair: pair, close: 100_000, range_position: 1, duration: 1.day)
    market_trade(ohlc, 100_000)
    trend = SmoothedTrend.new(trend: :neutral, flip: true, range_position: 1, ohlc:)

    BacktestService.call(backtest:, smoothed_trends: [trend])
    trade = backtest.reload.backtest_trades.sole

    assert_equal '9.604'.to_d, backtest.usd_volume
    assert_equal 0, backtest.token_volume
    assert_equal '9.604'.to_d, backtest.current_value
    assert_equal '0.196'.to_d, trade.fee
    assert_equal '0.00010'.to_d, trade.volume
    assert_equal 98_000, trade.price
    assert_equal backtest.usd_volume, trade.value
  end

  test 'trades on a bullish trend flip' do
    ohlc = ohlcs(:atom20230101)
    ohlc.update!(close: 100)
    market_trade(ohlc, 100)
    backtest = backtests(:atom)

    SmoothedMovingAverage.bulk_create(asset_pair: ohlc.asset_pair, duration: ohlc.duration)
    SmoothedTrend.bulk_create_for_duration(asset_pair: ohlc.asset_pair, duration: ohlc.duration)
    smoothed_trend = ohlc.smoothed_trend
    smoothed_trend.update!(trend: :bullish, flip: true)

    assert_changes 'BacktestTrade.count', to: 1 do
      BacktestService.call(backtest:, smoothed_trends: [smoothed_trend])
    end

    trade = BacktestTrade.last
    assert_equal trade.asset_pair_id, backtest.asset_pair_id
    assert_equal trade.iso8601_duration, backtest.iso8601_duration
    assert_equal trade.range_position, ohlc.range_position
    assert_equal trade.action, 'buy'
    assert_equal trade.volume, 96.078431
    assert_equal trade.fee, 200
    assert_equal trade.price, 102
  end

  test 'sells on a neutral trend flip' do
    ohlc = ohlcs(:atom20230101)
    ohlc.update!(close: 100)
    market_trade(ohlc, 100)
    backtest = backtests(:atom)
    backtest.update!(usd_volume: 0, token_volume: 1000)

    SmoothedMovingAverage.bulk_create(asset_pair: ohlc.asset_pair, duration: ohlc.duration)
    SmoothedTrend.bulk_create_for_duration(asset_pair: ohlc.asset_pair, duration: ohlc.duration)
    smoothed_trend = ohlc.smoothed_trend
    smoothed_trend.update!(trend: :neutral, flip: true)

    assert_changes 'BacktestTrade.count', to: 1 do
      BacktestService.call(backtest:, smoothed_trends: [smoothed_trend])
    end

    trade = BacktestTrade.last
    assert_equal trade.asset_pair_id, backtest.asset_pair_id
    assert_equal trade.iso8601_duration, backtest.iso8601_duration
    assert_equal trade.range_position, ohlc.range_position
    assert_equal 'sell', trade.action
    assert_equal 1000, trade.volume
    assert_equal 96_040, backtest.reload.usd_volume
    assert_equal trade.fee, 1960
    assert_equal trade.price, 98
  end

  test 'sells nothing when nothing is invested' do
    backtest = backtests(:atom)
    backtest.token_volume = 0
    ohlc = Ohlc.new(close: 100, range_position: 1)

    smoothed_trends = [SmoothedTrend.new(trend: :bearish, flip: true, range_position: 1, ohlc:)]

    assert_no_changes 'BacktestTrade.count' do
      BacktestService.call(backtest:, smoothed_trends:)
    end
  end

  test 'buys nothing when no usd is available' do
    backtest = backtests(:atom)
    backtest.usd_volume = 0
    ohlc = Ohlc.new(close: 100, range_position: 1)

    smoothed_trends = [SmoothedTrend.new(trend: :bullish, flip: true, range_position: 1, ohlc:)]

    assert_no_changes 'BacktestTrade.count' do
      BacktestService.call(backtest:, smoothed_trends:)
    end
  end

  test 'records the last backtest position' do
    backtest = backtests(:atom)
    ohlc = Ohlc.new(close: 100, range_position: 5)

    smoothed_trends = [
      SmoothedTrend.new(range_position: 3),
      SmoothedTrend.new(range_position: 4),
      SmoothedTrend.new(range_position: 5, ohlc:)
    ]

    assert_changes 'backtest.reload.last_range_position', to: 5 do
      BacktestService.call(backtest:, smoothed_trends:)
    end
  end

  test 'records the current value of the backtest' do
    backtest = backtests(:atom)
    backtest.update!(usd_volume: 5, token_volume: 5)
    ohlc = Ohlc.new(close: 100, range_position: 5)

    smoothed_trends = [
      SmoothedTrend.new(range_position: 3),
      SmoothedTrend.new(range_position: 4),
      SmoothedTrend.new(range_position: 5, ohlc:)
    ]

    assert_changes 'backtest.reload.current_value', to: 505 do
      BacktestService.call(backtest:, smoothed_trends:)
    end
  end

  private

  def market_trade(ohlc, price)
    Trade.create!(id: [ohlc.asset_pair_id, ohlc.range_position], price:, created_at: ohlc.range.end + 6.seconds,
                  volume: 1, action: :sell, order_type: :market, misc: '')
  end
end
