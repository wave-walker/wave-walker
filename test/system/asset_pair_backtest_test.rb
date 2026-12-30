# frozen_string_literal: true

require 'application_system_test_case'

class AssetPairBacktestTest < ApplicationSystemTestCase
  setup do
    asset_pair = asset_pairs(:atomusd)

    SmoothedMovingAverage.bulk_create(asset_pair:, duration: 1.day)
    SmoothedTrend.bulk_create_for_duration(asset_pair:, duration: 1.day)

    Trade.create!(id: [asset_pair.id, 1], price: 100, volume: 1, created_at: Time.utc(2023, 1, 8, 0, 0, 6),
                  action: :sell, order_type: :market, misc: '')
    Trade.create!(id: [asset_pair.id, 2], price: 100, volume: 1, created_at: Time.utc(2023, 3, 9, 0, 0, 7),
                  action: :buy, order_type: :market, misc: '')
    BacktestJob.perform_now(backtests(:atom))

    visit(root_path)
    click_on('Asset Pairs')
  end

  test 'an open purchase is displayed separately from realized performance' do
    backtests(:atom).backtest_trades.where(action: :sell).delete_all
    click_on('ATOMUSD')
    assert_selector '.tv-lightweight-charts'
    scroll_to(find('footer'))

    assert_text('Open position: 96.078431 tokens')
    assert_text('Closed trades 0', normalize_ws: true)
    assert_text('Net realized profit $0.00', normalize_ws: true)
  end

  test 'an unmatched sale shows an error instead of misleading statistics' do
    backtests(:atom).backtest_trades.where(action: :buy).delete_all
    click_on('ATOMUSD')
    assert_selector '.tv-lightweight-charts'
    scroll_to(find('footer'))

    assert_text('Inconsistent execution ledger')
    assert_no_text('Net realized profit')
  end

  test 'an empty ledger shows zero fees' do
    backtests(:atom).backtest_trades.delete_all
    click_on('ATOMUSD')
    assert_selector '.tv-lightweight-charts'
    scroll_to(find('footer'))

    assert_text('Closed trades 0', normalize_ws: true)
    assert_text('Profit factor N/A', normalize_ws: true)
    assert_text('Total trading fees: $0.00 (0.00% of starting capital)')
    assert_text('Total slippage: $0.00 (0.00% of starting capital)')
    assert_text('Total execution costs: $0.00 (0.00% of starting capital)')
  end

  test 'the ledger shows market execution times, prices and fees' do
    backtest = backtests(:atom).reload
    balances = backtest.slice(:usd_volume, :token_volume, :current_value)
    click_on('ATOMUSD')
    assert_selector '.tv-lightweight-charts'
    scroll_to(find('footer'))

    assert_text('Closed trades 1', normalize_ws: true)
    assert_text('Losses 1', normalize_ws: true)
    assert_text('Net realized profit -$772.63', normalize_ws: true)
    assert_text('Profit factor 0.00', normalize_ws: true)
    assert_text('2023-01-08 00:00:06 2023-03-09 00:00:07 $10,000.00 $9,227.37 -$772.63')
    assert_text('Total trading fees: $388.31 (3.88% of starting capital)')
    assert_text('Total slippage: $384.31 (3.84% of starting capital)')
    assert_text('Total execution costs: $772.63 (7.73% of starting capital)')
    assert_text('Executed at')
    assert_text('2023-03-09 00:00:07 SELL 96.078431 $100.00 $98.00 $192.16 $188.31 $9,227.37')
    assert_text('2023-01-08 00:00:06 BUY 96.078431 $100.00 $102.00 $192.16 $200.00 $9,800.00')
    assert_equal balances, backtest.reload.slice(:usd_volume, :token_volume, :current_value)
  end
end
