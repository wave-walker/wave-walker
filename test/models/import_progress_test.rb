# frozen_string_literal: true

require 'test_helper'

class ImportProgressTest < ActiveSupport::TestCase
  test 'missing on exchange takes precedence over awaiting trades' do
    asset_pairs(:atomusd).update!(missing_on_exchange_at: Time.current)

    assert_equal 'Missing on exchange', status
  end

  test 'the 28th candle completes warmup' do
    pair = asset_pairs(:atomusd)
    close = Time.utc(2025, 1, 2, 4)
    first = OhlcRangeValue.at(time: close - 28.hours, duration: 1.hour)
    27.times { |offset| add_candle(pair, first.position + offset) }
    add_trade(pair, close - 1.hour + 10.seconds, 1)

    assert_equal 'Warming up', status('PT1H')

    add_candle(pair, first.position + 27)
    add_trade(pair, close + 10.seconds, 2)

    assert_equal 'Trend due', status('PT1H')
  end

  test 'a pending signal needs another backtest only after an eligible trade arrives' do
    pair = asset_pairs(:atomusd)
    candle = Ohlc.where(asset_pair: pair).by_duration(1.day).last
    SmoothedTrend.create!(ohlc: candle, asset_pair: pair, trend: :bullish, fast_smma: 2, slow_smma: 1, flip: true)
    backtest = backtests(:atom)
    backtest.update!(last_range_position: candle.range_position, pending_signal_position: candle.range_position)
    add_trade(pair, candle.range.end_at + 5.seconds, 1)

    assert_equal 'Caught up', status

    add_trade(pair, candle.range.end_at + 6.seconds, 2)
    assert_equal 'Backtest due', status

    BacktestJob.perform_now(backtest)
    assert_equal 'Caught up', status
  end

  private

  def status(timeframe = 'P1D')
    ImportProgress.new(timeframe:).rows.sole.status
  end

  def add_candle(pair, position)
    Ohlc.create!(asset_pair: pair, range_position: position, duration: 1.hour,
                 open: 1, high: 1, low: 1, close: 1, volume: 1)
  end

  def add_trade(pair, time, id)
    pair.import_trade_page([Kraken::Trade.new(1, 1, time.to_i, 'b', 'l', '', id)],
                           cursor: (time.to_i * 1_000_000_000).to_s)
  end
end
