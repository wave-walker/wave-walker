# frozen_string_literal: true

require 'test_helper'

class BacktestTest < ActiveSupport::TestCase
  test 'an empty ledger has zero trading fees' do
    report = backtests(:atom).trade_performance

    assert_equal 0, report.fees
    assert_equal 0, report.capital_percentage(report.fees)
    assert_equal 0, report.slippage
    assert_equal 0, report.execution_costs
  end

  test 'fees include open purchases and sum exact values before display rounding' do
    backtest = backtests(:atom)
    backtest.backtest_trades.create!(ohlc: ohlcs(:atom20230101), action: :buy, volume: 1,
                                     reference_price: 100, price: 100, fee: '0.004', executed_at: Time.utc(2023, 1, 2))

    assert_equal BigDecimal('0.004'), backtest.trade_performance.fees

    backtest.backtest_trades.create!(ohlc: ohlcs(:atom20230102), action: :sell, volume: 1,
                                     reference_price: 101, price: 101, fee: '0.004', executed_at: Time.utc(2023, 1, 3))

    report = backtest.trade_performance
    assert_equal BigDecimal('0.008'), report.fees
    assert_equal BigDecimal('0.00008'), report.capital_percentage(report.fees)
    assert_equal 0, report.slippage
  end

  test 'execution costs include open purchases and sum exact price differences on both sides' do
    backtest = backtests(:atom)
    buy = backtest.backtest_trades.create!(
      ohlc: ohlcs(:atom20230101), action: :buy, volume: 10, fee: 1, executed_at: Time.utc(2023, 1, 2),
      reference_price: '100.00000000001', price: 102
    )
    assert_equal '100.00000000001'.to_d, buy.reload.reference_price
    assert_equal '19.9999999999'.to_d, backtest.trade_performance.slippage

    sell = backtest.backtest_trades.create!(
      ohlc: ohlcs(:atom20230102), action: :sell, volume: 10, fee: 1, executed_at: Time.utc(2023, 1, 3),
      reference_price: 100, price: 98
    )
    assert_equal 20, sell.slippage_cost
    report = backtest.trade_performance
    assert_equal '39.9999999999'.to_d, report.slippage
    assert_equal '41.9999999999'.to_d, report.execution_costs
  end

  test 'costs exclude other pairs and durations' do
    [[asset_pairs(:btcusd), 1.day], [asset_pairs(:atomusd), 1.hour]].each do |asset_pair, duration|
      other = Backtest.create!(asset_pair:, duration:)
      candle = Ohlc.create!(asset_pair:, duration:, range_position: 1, open: 1, high: 1, low: 1, close: 1, volume: 1)
      other.backtest_trades.create!(ohlc: candle, action: :buy, volume: 1, reference_price: 0.9, price: 1, fee: 1,
                                    executed_at: Time.utc(2023, 1, 1))
    end

    report = backtests(:atom).trade_performance
    assert_equal 0, report.fees
    assert_equal 0, report.slippage
    assert_nil report.open_position
    assert_predicate report, :valid?
  end

  test 'smoothed_trends, should retrun associated smoothed_trends' do
    ohlcs = [ohlcs(:atom20230101), ohlcs(:atom20230102), ohlcs(:atom20230103)]

    ohlcs.each do |ohlc|
      SmoothedTrend.create!(
        asset_pair: ohlc.asset_pair, iso8601_duration: ohlc.iso8601_duration, range_position: ohlc.range_position,
        fast_smma: 1.0, slow_smma: 1.0, trend: :bullish, flip: false
      )
    end

    backtest = backtests(:atom)

    assert_equal ohlcs.map(&:smoothed_trend), backtest.smoothed_trends
  end

  test 'backtest_results, should not retrun unrelated smoothed_trends' do
    asset_pair = asset_pairs(:atomusd)

    Ohlc.create!(
      asset_pair:, duration: 1.hour, range_position: 1,
      open: 1, high: 1, low: 1, close: 1, volume: 1
    )

    Ohlc.create!(
      asset_pair: asset_pairs(:btcusd), duration: 1.day,
      range_position: 1, open: 1, high: 1, low: 1, close: 1, volume: 1
    )

    backtest = backtests(:atom)

    assert_empty backtest.smoothed_trends
  end

  test 'new_smoothed_trends, should return untested smoothed_trends' do
    backtested_trend = SmoothedTrend.create!(
      asset_pair: ohlcs(:atom20230101).asset_pair,
      iso8601_duration: ohlcs(:atom20230101).iso8601_duration,
      range_position: ohlcs(:atom20230101).range_position,
      fast_smma: 1.0, slow_smma: 1.0, trend: :bullish, flip: false
    )

    ohlcs = [ohlcs(:atom20230102), ohlcs(:atom20230103)]
    ohlcs.each do |ohlc|
      SmoothedTrend.create!(
        asset_pair: ohlc.asset_pair, iso8601_duration: ohlc.iso8601_duration, range_position: ohlc.range_position,
        fast_smma: 1.0, slow_smma: 1.0, trend: :bullish, flip: false
      )
    end

    backtest = backtests(:atom)
    backtest.update(last_range_position: backtested_trend.range_position)

    assert_equal ohlcs.map(&:smoothed_trend), backtest.new_smoothed_trends
  end

  test '#usd_quantitiy, sets backtest funds to 10.000$ on creation' do
    backtest = Backtest.create!(asset_pair: asset_pairs(:btcusd), duration: 1.day)

    assert_equal backtest.usd_volume, 10_000
  end

  test '#current_value, sets current value to the usd volume on creation' do
    backtest = Backtest.create!(asset_pair: asset_pairs(:btcusd), duration: 1.day)

    assert_equal backtest.current_value, backtest.usd_volume
  end

  test '#percentage_change, should return the percentage change of the current value' do
    backtest = backtests(:atom)

    assert_equal backtest.percentage_change, 0

    backtest.update(current_value: 12_345)

    assert_equal backtest.percentage_change, 23.45

    backtest.update(current_value: 9876)

    assert_equal backtest.percentage_change, -1.24
  end
end
