# frozen_string_literal: true

require 'test_helper'

class NextNewOhlcRangeValueServiceTest < ActiveSupport::TestCase
  test 'starts with the earliest market time when IDs cross an hourly boundary' do
    asset_pair = asset_pairs(:atomusd)
    close = Time.utc(2025, 1, 1, 10)
    trades = [
      Kraken::Trade.new(1, 1, close.to_i + 15, 'b', 'l', '', 1),
      Kraken::Trade.new(1, 1, close.to_i - 1, 'b', 'l', '', 2)
    ]
    asset_pair.import_trade_page(trades, cursor: ((close.to_i + 15) * 1_000_000_000).to_s)

    assert_equal close, NextNewOhlcRangeValueService.call(asset_pair:, duration: 1.hour).end_at
  end

  test '.call, returns OhlcRangeValue at first trade when no OHLCs are present' do
    asset_pair = asset_pairs(:atomusd)
    duration = 1.hour
    timestamp = 4.hours.ago

    Trade.create!(
      id: [asset_pair.id, 1],
      price: 1,
      volume: 1,
      action: :buy,
      order_type: :market,
      misc: '',
      created_at: timestamp
    )

    expected_range = OhlcRangeValue.at(time: timestamp, duration:)

    assert_equal expected_range, NextNewOhlcRangeValueService.call(asset_pair:, duration:)
  end

  test '.call, returns the next OhlcRangeValue when OHLCs are present' do
    asset_pair = asset_pairs(:atomusd)
    duration = 1.hour

    ohlc_range = OhlcRangeValue.at(time: 3.hours.ago, duration:)

    Ohlc.create!(asset_pair:, range_position: ohlc_range.position, duration:,
                 open: 1, high: 1, low: 1, close: 1, volume: 1)
    expected_range = OhlcRangeValue.at(time: 2.hours.ago, duration:)

    assert_equal expected_range, NextNewOhlcRangeValueService.call(asset_pair:, duration:)
  end
end
