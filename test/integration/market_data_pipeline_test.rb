# frozen_string_literal: true

require 'test_helper'

class MarketDataPipelineTest < ActiveJob::TestCase
  test 'hourly signals settle at the signal candle close with slippage and USD fees' do
    pair = asset_pairs(:atomusd)
    backtest = pair.backtests.create!(duration: 1.hour)
    stub_trade_history(since: 0)

    process_history(pair, backtest)

    assert_equal 6, pair.trades.count
    candles = Ohlc.where(asset_pair: pair).by_duration(1.hour).order(:range_position)
    assert_equal (1000..1028).to_a, candles.pluck(:range_position)
    assert_equal [[80, 80, 80, 80, 1]] + ([[80, 80, 80, 80, 0]] * 26) + [[90, 110, 90, 98, 9], [62, 62, 62, 62, 5]],
                 candles.pluck(:open, :high, :low, :close, :volume)

    averages = SmoothedMovingAverage.where(asset_pair: pair).by_duration(1.hour).order(:interval)
    assert_equal(%w[81.25 81.052632 80.8 80.714286].map(&:to_d),
                 averages.where(range_position: 1027).pluck(:value).map { it.round(6) })
    assert_equal(%w[80.046875 80.049861 80.048 80.045919].map(&:to_d),
                 averages.where(range_position: 1028).pluck(:value).map { it.round(6) })
    assert_equal [[1027, 'bullish', true], [1028, 'neutral', true]],
                 backtest.smoothed_trends.order(:range_position).pluck(:range_position, :trend, :flip)

    ledger = backtest.backtest_trades.reorder(:range_position)
    assert_equal [
      [1027, 'buy', '99.96'.to_d, '98.039215'.to_d, 200, '9799.999931'.to_d],
      [1028, 'sell', '60.76'.to_d, '98.039215'.to_d, '119.137254'.to_d, '5837.725449'.to_d]
    ], ledger.pluck(:range_position, :action, :price, :volume, :fee, :settled_value)
    assert_equal 1028, backtest.reload.last_range_position
    assert_equal 0, backtest.token_volume
    assert_equal '5837.725518'.to_d, backtest.usd_volume
    assert_equal '5837.725518'.to_d, backtest.current_value
  end

  test 'replaying the same trades preserves hourly results and processing progress' do
    pair = asset_pairs(:atomusd)
    backtest = pair.backtests.create!(duration: 1.hour)
    stub_trade_history(since: 0)
    process_history(pair, backtest)
    original = snapshot(pair, backtest)
    assert_equal 2, original.fetch(:ledger).size
    replay = stub_trade_history(since: 1029.hours.to_i + 10)

    process_history(pair, backtest)

    assert_requested replay, times: 1
    assert_equal original, snapshot(pair, backtest)
  end

  test 'a failed sale rolls back with its progress and retries from the completed buy' do
    pair = asset_pairs(:atomusd)
    backtest = pair.backtests.create!(duration: 1.hour)
    stub_trade_history(since: 0)
    TradeImportJob.perform_now
    perform_enqueued_jobs { OhlcJob.perform_now(asset_pair: pair.reload, duration: 1.hour) }
    uninterrupted = uninterrupted_result(backtest)
    BacktestJob.new.each_iteration([backtest.reload.new_smoothed_trends.first], backtest)
    checkpoint = snapshot(pair, backtest)
    assert_equal 1027, backtest.last_range_position
    assert_equal ['buy'], backtest.backtest_trades.pluck(:action)

    reject_sale_progress do
      error = assert_raises(ActiveRecord::StatementInvalid) { BacktestJob.perform_now(backtest) }
      assert_match(/sale progress rejected/, error.message)
    end
    assert_equal checkpoint, snapshot(pair, backtest)
    BacktestJob.perform_now(Backtest.find(backtest.id))

    assert_equal 1028, backtest.reload.last_range_position
    assert_equal uninterrupted, backtest_result(backtest)
  end

  private

  def uninterrupted_result(backtest)
    result = nil
    Backtest.transaction(requires_new: true) do
      BacktestJob.perform_now(backtest)
      result = backtest_result(backtest)
      raise ActiveRecord::Rollback
    end
    result
  end

  def backtest_result(backtest)
    {
      balances: backtest.reload.attributes.except('created_at', 'updated_at'),
      ledger: backtest.backtest_trades.map { it.attributes.except('created_at', 'updated_at') }
    }
  end

  def reject_sale_progress
    connection = Backtest.connection
    connection.execute <<~SQL.squish
      CREATE TEMP TRIGGER reject_sale_progress BEFORE UPDATE OF last_range_position ON backtests
      WHEN (NEW.asset_pair_id, NEW.iso8601_duration, NEW.last_range_position) IN (
        SELECT asset_pair_id, iso8601_duration, range_position FROM backtest_trades WHERE action = 'sell')
      BEGIN SELECT RAISE(ABORT, 'sale progress rejected'); END
    SQL
    yield
  ensure
    connection.execute('DROP TRIGGER IF EXISTS temp.reject_sale_progress')
  end

  def trade_history
    [
      ['80', '1', 1000.hours.to_i, 'b', 'l', '', 1],
      ['90', '2', 1027.hours.to_i, 'b', 'l', '', 2],
      ['110', '3', 1027.hours.to_i + 1, 'b', 'l', '', 3],
      ['98', '4', 1027.hours.to_i + 2, 's', 'l', '', 4],
      ['62', '5', 1028.hours.to_i, 's', 'l', '', 5],
      ['120', '6', 1029.hours.to_i + 10, 'b', 'l', '', 6]
    ]
  end

  def stub_trade_history(since:)
    stub_request(:get, 'https://api.kraken.com/0/public/Trades')
      .with(query: { count: 1000, pair: 'ATOMUSD', since: })
      .to_return_json(body: { error: [], result: { ATOMUSD: trade_history, last: '7' } })
  end

  def process_history(pair, backtest)
    TradeImportJob.perform_now
    perform_enqueued_jobs { OhlcJob.perform_now(asset_pair: pair.reload, duration: 1.hour) }
    BacktestJob.perform_now(backtest)
  end

  def hourly_records(model, pair, *order)
    model.where(asset_pair: pair).by_duration(1.hour).order(:range_position, *order).map(&:attributes)
  end

  def snapshot(pair, backtest)
    {
      imported_until: pair.reload.imported_until,
      trades: pair.trades.order(:id).map(&:attributes),
      candles: hourly_records(Ohlc, pair),
      averages: hourly_records(SmoothedMovingAverage, pair, :interval),
      backtest: backtest.reload.attributes,
      trends: backtest.smoothed_trends.order(:range_position).map(&:attributes),
      ledger: backtest.backtest_trades.map(&:attributes)
    }
  end
end
