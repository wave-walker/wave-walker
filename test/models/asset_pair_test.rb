# frozen_string_literal: true

require 'test_helper'

class AssetPairTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test 'trades remain recent for exactly one hour' do
    freeze_time
    pair = asset_pairs(:atomusd)
    assert_not pair.recent_trades?

    pair.trade_cursor = (1.hour.ago.to_i * 1_000_000_000).to_s
    assert_predicate pair, :recent_trades?
    travel 1.second
    assert_not pair.recent_trades?
  end

  test '#import' do
    asset_pair = asset_pairs(:btcusd)

    assert_changes -> { asset_pair.reload.importing? }, to: true do
      asset_pair.import
    end
  end

  test '#reset_backtest, reset backtest for each timeframe' do
    asset_pair = AssetPair.create!(
      name: 'FOOUSD',
      name_on_exchange: 'FOOXDS',
      importing: false,
      base: 'FOO',
      quote: 'ZUSD',
      cost_decimals: 3,
      lot_decimals: 8
    )

    asset_pair.backtests.update_all(usd_volume: 0) # rubocop:disable Rails/SkipsModelValidations
    asset_pair.reset_backtests

    asset_pair.reload.backtests.each do |backtest|
      assert_equal(backtest.usd_volume, Backtest::BACKTEST_FUND)
    end
  end

  test '#after_create, creates backtests for each timeframe' do
    assert_changes 'Backtest.count', 6 do
      AssetPair.create!(
        name: 'FOOUSD',
        name_on_exchange: 'FOOXDS',
        importing: false,
        base: 'FOO',
        quote: 'ZUSD',
        cost_decimals: 3,
        lot_decimals: 8
      )
    end
  end
end
