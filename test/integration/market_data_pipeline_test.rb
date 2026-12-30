# frozen_string_literal: true

require 'test_helper'

class MarketDataPipelineTest < ActiveJob::TestCase
  test 'hourly signals settle on the first eligible market trade with slippage and USD fees' do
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
    assert_equal(%w[80.046875 80.049861 80.048 80.045918].map(&:to_d),
                 averages.where(range_position: 1028).pluck(:value).map { it.round(6) })
    assert_equal [[1027, 'bullish', true], [1028, 'neutral', true]],
                 backtest.smoothed_trends.order(:range_position).pluck(:range_position, :trend, :flip)

    assert_hourly_results(backtest)
  end

  test 'replaying the same trades preserves hourly results and processing progress' do
    pair = asset_pairs(:atomusd)
    backtest = pair.backtests.create!(duration: 1.hour)
    stub_trade_history(since: 0)
    process_history(pair, backtest)
    original = snapshot(pair, backtest)
    assert_equal 2, original.fetch(:ledger).size
    replay = stub_trade_history(since: pair.reload.trade_cursor)

    process_history(pair, backtest)

    assert_requested replay, times: 1
    assert_equal original, snapshot(pair, backtest)
  end

  test 'a failed sale rolls back with its progress and retries from the completed buy' do
    pair = asset_pairs(:atomusd)
    backtest = pair.backtests.create!(duration: 1.hour)
    stub_trade_history(since: 0)
    TradeImportJob.perform_now(pair)
    perform_enqueued_jobs { OhlcJob.perform_now(asset_pair: pair.reload, duration: 1.hour) }
    uninterrupted = uninterrupted_result(backtest)
    BacktestJob.new.each_iteration([backtest.reload.new_smoothed_trends.first], backtest)
    checkpoint = snapshot(pair, backtest)
    assert_equal 1027, backtest.last_range_position
    assert_equal ['buy'], backtest.backtest_trades.pluck(:action)

    reject_sale_progress do
      error = assert_raises(ActiveRecord::StatementInvalid) { BacktestJob.perform_now(backtest) }
      assert_match(/reject_sale_progress/, error.message)
    end
    assert_equal checkpoint, snapshot(pair, backtest)
    BacktestJob.perform_now(Backtest.find(backtest.id))

    assert_equal 1028, backtest.reload.last_range_position
    assert_equal uninterrupted, backtest_result(backtest)
  end

  test 'importing the sale later preserves the first execution and matches a single import' do
    pair = asset_pairs(:atomusd)
    backtest = pair.backtests.create!(duration: 1.hour)
    stub_trade_history(since: 0, trades: trade_history.take(5))
    process_history(pair, backtest)
    buy = backtest.reload.backtest_trades.sole
    assert_predicate buy, :buy?
    stub_trade_history(since: pair.reload.trade_cursor, trades: trade_history.last(1))

    process_history(pair, backtest.reload)

    assert_equal buy.attributes, backtest.backtest_trades.find(buy.id).attributes
    assert_hourly_results(backtest)
  end

  test 'import preserves exact Kraken prices and volumes' do
    pair = asset_pairs(:atomusd)
    stub_trade_history(since: 0, trades: precise_trades)

    TradeImportJob.perform_now(pair)

    assert_equal '0.35802467913580245'.to_d, pair.trades.sum(:volume)
    assert_equal '100000.00000000002'.to_d, pair.trades.maximum(:price)
    assert_equal [%w[100000.00000000001 0.12345678901234567].map(&:to_d),
                  %w[100000.00000000002 0.23456789012345678].map(&:to_d)],
                 pair.reload.trades.in_market_order.pluck(:price, :volume)
  end

  test 'hourly candles preserve exact prices and summed volume' do
    pair = asset_pairs(:atomusd)
    stub_trade_history(since: 0, trades: precise_trades)
    TradeImportJob.perform_now(pair)

    OhlcService.call(asset_pair: pair, ranges: [trade_hour])

    assert_equal %w[100000.00000000001 100000.00000000002 100000.00000000001
                    100000.00000000002 0.35802467913580245].map(&:to_d), hourly_values(pair).sole
  end

  test 'a separate batch carries the exact close into an empty hour' do
    pair = asset_pairs(:atomusd)
    stub_trade_history(since: 0, trades: precise_trades)
    TradeImportJob.perform_now(pair)
    OhlcService.call(asset_pair: pair, ranges: [trade_hour])

    OhlcService.call(asset_pair: pair.reload, ranges: [trade_hour.next])

    close = '100000.00000000002'.to_d
    assert_equal 2, hourly_values(pair).size
    assert_equal [close, close, close, close, 0], hourly_values(pair).last
  end

  test 'changing exchange precision preserves exact history on regeneration' do
    pair = asset_pairs(:atomusd)
    stub_trade_history(since: 0, trades: precise_trades)
    TradeImportJob.perform_now(pair)
    OhlcService.call(asset_pair: pair, ranges: [trade_hour, trade_hour.next])
    original = hourly_values(pair)

    pair.update!(cost_decimals: 1, lot_decimals: 2)
    Ohlc.where(asset_pair: pair).by_duration(1.hour).destroy_all
    OhlcService.call(asset_pair: pair.reload, ranges: [trade_hour, trade_hour.next])

    assert_equal precise_trades.map { it.take(2).map(&:to_d) }, pair.trades.in_market_order.pluck(:price, :volume)
    assert_equal original, hourly_values(pair)
  end

  test 'a repeated trade contributes its original exact volume only once' do
    pair = asset_pairs(:atomusd)
    stub_trade_history(since: 0, trades: precise_trades.first(1))
    TradeImportJob.perform_now(pair)
    repeated = ['99', '1', 1000.hours.to_i, 'b', 'l', '', 1]
    stub_trade_history(since: pair.reload.trade_cursor, trades: [repeated, precise_trades.last])

    TradeImportJob.perform_now(pair)
    OhlcService.call(asset_pair: pair, ranges: [trade_hour])

    assert_equal precise_trades.map { it.take(2).map(&:to_d) },
                 pair.reload.trades.in_market_order.pluck(:price, :volume)
    assert_equal '0.35802467913580245'.to_d, hourly_values(pair).sole.last
  end

  private

  def precise_trades
    [
      ['100000.00000000001', '0.12345678901234567', 1000.hours.to_i, 'b', 'l', '', 1],
      ['100000.00000000002', '0.23456789012345678', 1000.hours.to_i + 1, 's', 'l', '', 2]
    ]
  end

  def trade_hour
    OhlcRangeValue.at(duration: 1.hour, time: Time.zone.at(1000.hours.to_i))
  end

  def hourly_values(pair)
    Ohlc.where(asset_pair: pair).by_duration(1.hour).order(:range_position).pluck(:open, :high, :low, :close, :volume)
  end

  def assert_hourly_results(backtest)
    ledger = backtest.backtest_trades.reorder(:range_position)
    assert_ledger(ledger)
    assert_balances(backtest)
  end

  def assert_ledger(ledger)
    assert_equal [62, 120], ledger.pluck(:reference_price)
    assert_equal [
      [1027, 'buy', '63.24'.to_d, '154.965211'.to_d, 200, '9799.999944'.to_d],
      [1028, 'sell', '117.6'.to_d, '154.965211'.to_d, '364.478176'.to_d, '17859.430638'.to_d]
    ], ledger.pluck(:range_position, :action, :price, :volume, :fee, :settled_value)
    assert_equal [3_700_810, 3_704_410], ledger.pluck(:executed_at).map(&:to_i)
  end

  def assert_balances(backtest)
    assert_equal 1028, backtest.reload.last_range_position
    assert_equal 0, backtest.token_volume
    assert_equal '17859.430694'.to_d, backtest.usd_volume
    assert_equal '17859.430694'.to_d, backtest.current_value
    assert_nil backtest.pending_signal_position
  end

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
    connection.add_check_constraint :backtests, 'last_range_position <> 1028', name: 'reject_sale_progress'
    yield
  ensure
    connection.remove_check_constraint :backtests, name: 'reject_sale_progress'
  end

  def trade_history
    [
      ['80', '1', 1000.hours.to_i, 'b', 'l', '', 1],
      ['90', '2', 1027.hours.to_i, 'b', 'l', '', 2],
      ['110', '3', 1027.hours.to_i + 1, 'b', 'l', '', 3],
      ['98', '4', 1027.hours.to_i + 2, 's', 'l', '', 4],
      ['62', '5', 1028.hours.to_i + 10, 's', 'l', '', 5],
      ['120', '6', 1029.hours.to_i + 10, 'b', 'l', '', 6]
    ]
  end

  def stub_trade_history(since:, trades: trade_history)
    cursor = (trades.last.fetch(2) * 1_000_000_000).to_s
    stub_request(:get, 'https://api.kraken.com/0/public/Trades')
      .with(query: { count: 1000, pair: 'ATOMUSD', since: })
      .to_return_json(body: { error: [], result: { ATOMUSD: trades, last: cursor } })
  end

  def process_history(pair, backtest)
    TradeImportJob.perform_now(pair)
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
