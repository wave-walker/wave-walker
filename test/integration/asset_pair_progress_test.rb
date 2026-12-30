# frozen_string_literal: true

require 'test_helper'

class AssetPairProgressTest < ActionDispatch::IntegrationTest
  test 'shows all active imports together' do
    25.times do |index|
      pair = asset_pairs(:atomusd).dup
      pair.name = pair.name_on_exchange = format('PAIR%02d', index)
      pair.save!
    end

    get asset_pairs_path

    assert_select '#asset-pairs tbody tr', count: 26
    assert_select 'a', text: 'PAIR24'
    assert_select 'nav[aria-label="Pages"]', count: 0
  end

  test 'shows active imports awaiting trades and links to the selected timeframe' do
    get asset_pairs_path(iso8601_duration: 'PT1H')

    assert_select '#asset-pairs tbody tr', count: 1
    assert_select 'a[href=?]', asset_pair_path(asset_pairs(:atomusd), iso8601_duration: 'PT1H'), text: 'ATOMUSD'
    assert_select 'td', text: 'Awaiting trades'
    assert_select '#asset-pairs tbody td', text: '—', count: 4
  end

  test 'distinguishes an open interval from a candle ready for processing' do
    pair = asset_pairs(:btcusd)
    pair.import
    time = Time.utc(2025, 1, 1, 9, 15)
    pair.import_trade_page([Kraken::Trade.new(1, 1, time.to_i, 'b', 'l', '', 1)],
                           cursor: (time.to_i * 1_000_000_000).to_s)

    get asset_pairs_path(iso8601_duration: 'PT1H')
    assert_select 'td', text: 'Waiting for close'
    assert_select 'td', text: '2025-01-01 09:15:00'

    pair.update!(trade_cursor: ((time.change(hour: 10) + 10.seconds).to_i * 1_000_000_000).to_s)
    get asset_pairs_path(iso8601_duration: 'PT1H')
    assert_select 'td', text: 'Candles due'
  end

  test 'compares the latest daily candle, trend and backtest checkpoint' do
    pair = asset_pairs(:atomusd)
    candle = Ohlc.where(asset_pair: pair).by_duration(1.day).last
    close = candle.range.end_at
    pair.import_trade_page([Kraken::Trade.new(1, 1, close.to_i, 'b', 'l', '', 1)],
                           cursor: ((close.to_i + 10) * 1_000_000_000).to_s)
    get asset_pairs_path
    assert_select 'td', text: 'Trend due'

    SmoothedTrend.create!(ohlc: candle, asset_pair: pair, trend: :neutral, fast_smma: 1, slow_smma: 1, flip: false)

    get asset_pairs_path
    assert_select 'td', text: 'Backtest due'

    backtests(:atom).update!(last_range_position: candle.range_position)
    get asset_pairs_path
    assert_select 'td', text: 'Caught up'
    assert_select 'td', text: I18n.l(close, format: :table), count: 4
  end
end
