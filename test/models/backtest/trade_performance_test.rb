# frozen_string_literal: true

require 'test_helper'

class TradePerformanceTest < ActiveSupport::TestCase
  def trade(action, value, volume: 1)
    BacktestTrade.new(action:, volume:, settled_value: value, fee: 1, price: 99, reference_price: 100)
  end

  def report(*trades)
    Backtest::TradePerformance.new(trades)
  end

  test 'settled proceeds include sale costs and entry adds only the purchase fee' do
    trades = [150, 50, -80, -20, 0].flat_map { |profit| [trade(:buy, 199), trade(:sell, 200 + profit)] }
    result = report(*trades)

    assert_equal [150, 50, -80, -20, 0], result.round_trips.map(&:profit)
    assert_equal 200, result.round_trips.first.entry_cost
    assert_equal 350, result.round_trips.first.exit_proceeds
    assert_equal [5, 2, 2, 1], [result.closed, result.wins, result.losses, result.break_even]
    assert_equal 40, result.win_rate
    assert_equal 100, result.average_win
    assert_equal(-50, result.average_loss)
    assert_equal 200, result.winning_profit
    assert_equal(-100, result.total_losses)
    assert_equal 100, result.net_profit
    assert_equal 2, result.profit_factor
  end

  test 'empty and open ledgers have no realized performance' do
    buy = trade(:buy, 99)
    assert_equal buy, report(buy).open_position
    [report, report(buy)].each do |result|
      assert_equal 0, result.closed
      assert_equal 0, result.net_profit
      assert_nil result.win_rate
      assert_nil result.average_win
      assert_nil result.average_loss
      assert_nil result.profit_factor
    end
  end

  test 'tiny results are classified before rounding' do
    winner = report(trade(:buy, 99), trade(:sell, '100.0001'))
    assert_equal 1, winner.wins
    assert_nil winner.profit_factor
    assert_nil winner.average_loss
    loser = report(trade(:buy, 99), trade(:sell, '99.9999'))
    assert_equal 1, loser.losses
    assert_equal 0, loser.profit_factor
    assert_nil loser.average_win
  end

  test 'unmatched sales, repeated purchases, missing settlement and partial exits invalidate the report' do
    buy = trade(:buy, 99)
    assert_not report(trade(:sell, 100)).valid?
    assert_not report(buy, buy).valid?
    assert_not report(buy, trade(:sell, nil)).valid?
    assert_not report(buy, trade(:sell, 100, volume: 2)).valid?
  end

  test 'the report retains only the selected page and totals every round trip' do
    trades = [trade(:buy, 99), trade(:sell, 110)] * 51
    result = Backtest::TradePerformance.new(trades, positions: 101..102)

    assert_equal 51, result.closed
    assert_equal 1, result.round_trips.size
    assert_equal trades.last(2), result.executions
    assert_equal 510, result.net_profit
  end

  test 'the middle page contains only its executions and completed trades' do
    trades = (1..101).flat_map { |profit| [trade(:buy, 99), trade(:sell, 100 + profit)] }

    result = Backtest::TradePerformance.new(trades, positions: 101..200)

    assert_equal trades[100, 100], result.executions
    assert_equal (51..100).to_a, result.round_trips.map(&:profit)
    assert_equal 101, result.closed
  end

  test 'one-row batches pair by execution time then position across repeated reads' do
    backtest = backtests(:atom)
    time = Time.utc(2023, 1, 3)
    [[:sell, 103, time], [:buy, 99, time - 1], [:buy, 105, time]].each_with_index do |(action, value, at), i|
      backtest.backtest_trades.create!(ohlc: ohlcs("atom2023010#{i + 1}"), action:, settled_value: value,
                                       volume: 1, fee: 1, price: 100, reference_price: 100, executed_at: at)
    end
    2.times do
      result = backtest.trade_performance(batch_size: 1)
      assert_predicate result, :valid?
      assert_equal 3, result.net_profit
      assert_equal 105, result.open_position.settled_value
    end
  end
end
