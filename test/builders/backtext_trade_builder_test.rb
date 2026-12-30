# frozen_string_literal: true

require 'test_helper'

class BacktestTradeBuilderTest < ActiveSupport::TestCase
  test 'simulates purchase of tokens at market with fee and slippage' do
    range_position = 19_358
    market_trade = Trade.new(price: 100, created_at: Time.current)
    action = :buy
    backtest = backtests(:atom)
    backtest.usd_volume = 5000.0
    backtest.token_volume = 0

    assert_equal BacktestTradeBuilder.build(market_trade:, range_position:, action:, backtest:), {
      asset_pair_id: 1,
      iso8601_duration: 'P1D',
      fee: 100,
      volume: 48.039215,
      reference_price: 100,
      price: 102,
      action: :buy,
      executed_at: market_trade.created_at,
      range_position: 19_358
    }
  end

  test 'simulates selling of tokens at market with fee and slippage' do
    range_position = 19_358
    market_trade = Trade.new(price: 150, created_at: Time.current)
    action = :sell
    backtest = backtests(:atom)
    backtest.usd_volume = 0
    backtest.token_volume = 25.0

    assert_equal BacktestTradeBuilder.build(market_trade:, range_position:, action:, backtest:), {
      asset_pair_id: 1,
      iso8601_duration: 'P1D',
      fee: 73.5,
      volume: 25,
      reference_price: 150,
      price: 147,
      action: :sell,
      executed_at: market_trade.created_at,
      range_position: 19_358
    }
  end
end
