# frozen_string_literal: true

require 'test_helper'

class BacktestJobTest < ActiveJob::TestCase
  test '#perform, execute a backtest for batch of trends' do
    backtest = backtests(:atom)

    SmoothedMovingAverage.bulk_create(asset_pair: backtest.asset_pair, duration: backtest.duration)
    SmoothedTrend.bulk_create_for_duration(asset_pair: backtest.asset_pair, duration: backtest.duration)

    smoothed_trends = backtest.new_smoothed_trends

    BacktestService.expects(:call).with(backtest:, smoothed_trends:)

    BacktestJob.perform_now(backtest)
  end

  test '#perform, dose nothing when no trends are generated' do
    backtest = backtests(:atom)

    assert_no_changes 'backtest.reload.attributes' do
      BacktestJob.perform_now(backtest)
    end
  end

  test '#concurrency_key, is unique for asset pair and duration' do
    backtest = backtests(:atom)
    job = BacktestJob.perform_later(backtest)

    assert_equal 'BacktestJob/Backtest/1/P1D', job.concurrency_key
  end

  test 'executes once at the first eligible price after a later import without another candle' do
    backtest = backtests(:atom)
    candle = ohlcs(:atom20230101)
    signal(candle, :bullish)
    trade(candle, 1, 2, 80)
    trade(candle, 2, 5, 90)
    trade(candle, 3, 5.5, 95, pair: asset_pairs(:btcusd))
    BacktestJob.perform_now(backtest)
    assert_empty backtest.reload.backtest_trades
    assert_equal 10_000, backtest.usd_volume

    trade(candle, 6, 6, 110)
    trade(candle, 5, 6, 100)
    trade(candle, 4, 7, 120)
    BacktestJob.perform_now(backtest.reload)
    BacktestJob.perform_now(backtest.reload)

    buy = backtest.reload.backtest_trades.sole
    assert_equal 100, buy.reference_price
    assert_equal 102, buy.price
    assert_equal candle.range.end + 6.seconds, buy.executed_at
    assert_equal '96.078431'.to_d, buy.volume
    assert_equal 200, buy.fee
  end

  test 'an unactionable sell cancels a buy even when a trade coincides with the sell signal' do
    backtest = backtests(:atom)
    first = ohlcs(:atom20230101)
    second = ohlcs(:atom20230102)
    signal(first, :bullish)
    signal(second, :neutral)
    trade(second, 1, 5, 100)
    trade(second, 2, 6, 90)

    BacktestJob.perform_now(backtest)

    assert_empty backtest.reload.backtest_trades
    assert_nil backtest.pending_signal_position
    assert_equal 10_000, backtest.usd_volume
  end

  test 'does not look past an unprocessed signal at the next batch boundary' do
    backtest = backtests(:atom)
    first = ohlcs(:atom20230101)
    second = ohlcs(:atom20230102)
    buy = signal(first, :bullish)
    signal(second, :neutral)
    trade(second, 1, 7, 100)

    BacktestJob.new.each_iteration([buy], backtest)
    assert_equal first.range_position, backtest.reload.pending_signal_position
    BacktestJob.perform_now(backtest)

    assert_empty backtest.reload.backtest_trades
    assert_nil backtest.pending_signal_position
  end

  test 'the original signal survives an unchanged trend and a long gap in trading' do
    backtest = backtests(:atom)
    first = ohlcs(:atom20230101)
    signal(first, :bullish)
    BacktestJob.perform_now(backtest)
    signal(ohlcs(:atom20230102), :bullish, flip: false)
    BacktestJob.perform_now(backtest.reload)
    assert_equal first.range_position, backtest.reload.pending_signal_position

    trade(ohlcs(:atom20230103), 1, 6, 100)
    BacktestJob.perform_now(backtest.reload)

    assert_equal first.range_position, backtest.reload.backtest_trades.sole.range_position
    assert_nil backtest.pending_signal_position
  end

  private

  def signal(candle, trend, flip: true)
    SmoothedTrend.create!(asset_pair: candle.asset_pair, duration: candle.duration,
                          range_position: candle.range_position,
                          fast_smma: 1, slow_smma: 2, trend:, flip:)
  end

  def trade(candle, id, seconds, price, pair: candle.asset_pair)
    Trade.create!(id: [pair.id, id], created_at: candle.range.end + seconds.seconds, price:,
                  volume: '0.001', action: :sell, order_type: :market, misc: '')
  end
end
