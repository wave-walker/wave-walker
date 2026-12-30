# frozen_string_literal: true

require 'test_helper'

class SmoothedMovingAverageTest < ActiveSupport::TestCase
  test '.create_initial_sma returns nil when not enough OHLCs exist' do
    asset_pair = asset_pairs(:atomusd)
    duration = 2.days
    interval = 3

    result = SmoothedMovingAverage.create_initial_sma(asset_pair:, duration:, interval:)

    assert_nil result
  end

  test '.create_initial_sma calculates correct SMA value' do
    asset_pair = asset_pairs(:atomusd)
    duration = 1.day
    interval = 5

    sma = SmoothedMovingAverage.create_initial_sma(asset_pair:, duration:, interval:)

    # Expected calculation:
    # OHLCs from range_position 19327 to 19331 (5 OHLCs)
    # atom20221201: hl2 = (10.5699 + 10.1432) / 2 = 10.35655
    # atom20221202: hl2 = (10.3772 + 10.1234) / 2 = 10.2503
    # atom20221203: hl2 = (10.4088 + 9.9905) / 2 = 10.19965
    # atom20221204: hl2 = (10.2816 + 10.033) / 2 = 10.1573
    # atom20221205: hl2 = (10.5662 + 10.1322) / 2 = 10.3492
    # SMA = (10.35655 + 10.2503 + 10.19965 + 10.1573 + 10.3492) / 5 = 10.2626
    assert_equal '10.2626'.to_d, sma.reload.value
  end

  test 'the seed rounds a repeating third to 18 places regardless of cost precision' do
    pair = asset_pairs(:atomusd)
    pair.update!(cost_decimals: 2)
    %w[0.2 0.3 0.5].each_with_index do |price, position|
      Ohlc.create!(asset_pair: pair, duration: 1.hour, range_position: position, volume: 1,
                   high: price, low: price, open: price, close: price)
    end

    seed = SmoothedMovingAverage.create_initial_sma(asset_pair: pair, duration: 1.hour, interval: 3)

    assert_equal '0.333333333333333333'.to_d, seed.reload.value
  end

  test 'the seed rounds a halfway midpoint up at the eighteenth decimal place' do
    pair = asset_pairs(:atomusd)
    Ohlc.create!(asset_pair: pair, duration: 1.hour, range_position: 1, high: '1.000000000000000001',
                 low: 1, open: 1, close: 1, volume: 1)

    seed = SmoothedMovingAverage.create_initial_sma(asset_pair: pair, duration: 1.hour, interval: 1)

    assert_equal '1.000000000000000001'.to_d, seed.reload.value
  end

  test '.bulk_create_interval calculates mathematically correct SMMA values (SMA for first, SMMA for later)' do
    asset_pair = asset_pairs(:atomusd)
    duration = 1.day
    interval = 3

    SmoothedMovingAverage.bulk_create_interval(asset_pair: asset_pair, duration: duration, interval: interval)
    sma, smma1, smma2 = SmoothedMovingAverage.where(asset_pair:, interval:).by_duration(duration).order(:range_position)
                                             .take(3)

    assert_equal '10.268833333333333333'.to_d, sma.value
    assert_equal '10.231655555555555555'.to_d, smma1.value
    assert_equal '10.270837037037037037'.to_d, smma2.value
  end

  test 'all four rounded averages match after resuming or recalculating with different precision' do
    asset_pair = asset_pairs(:atomusd)
    asset_pair.update!(cost_decimals: 2)
    prices = Array.new(27, '1.006') + %w[1.007 1.0051]
    prices.each_with_index do |price, position|
      Ohlc.create!(asset_pair:, duration: 1.hour, range_position: position, volume: 1,
                   high: price, low: price, open: price, close: price)
    end
    averages = SmoothedMovingAverage.where(asset_pair:).by_duration(1.hour).order(:range_position, :interval)
    SmoothedMovingAverage.bulk_create(asset_pair:, duration: 1.hour)
    uninterrupted = averages.pluck(:value)

    averages.where(range_position: 28).destroy_all
    assert_difference -> { averages.count }, 4 do
      SmoothedMovingAverage.bulk_create(asset_pair:, duration: 1.hour)
    end

    assert_equal %w[1.006062500000000000 1.006052631578947368 1.006040000000000000 1.006035714285714286].map(&:to_d),
                 averages.where(range_position: 27).pluck(:value)
    assert_equal %w[1.006002343750000000 1.006002493074792243 1.006002400000000000 1.006002295918367347].map(&:to_d),
                 averages.where(range_position: 28).pluck(:value)
    assert_equal uninterrupted, averages.pluck(:value)

    averages.destroy_all
    asset_pair.update!(cost_decimals: 8, lot_decimals: 3)
    SmoothedMovingAverage.bulk_create(asset_pair:, duration: 1.hour)

    assert_equal uninterrupted, averages.reload.pluck(:value)
  end

  test '.bulk_create_interval creates one average per candle from the seed even across a gap' do
    pair = asset_pairs(:atomusd)
    [100, 101, 102, 105, 106].each do |position|
      price = position == 100 ? 2 : 1
      Ohlc.create!(asset_pair: pair, duration: 1.hour, range_position: position, volume: 1,
                   high: price, low: price, open: price, close: price)
    end

    SmoothedMovingAverage.bulk_create_interval(asset_pair: pair, duration: 1.hour, interval: 3)

    records = SmoothedMovingAverage.where(asset_pair: pair, interval: 3).by_duration(1.hour).order(:range_position)
    assert_equal [102, 105, 106], records.pluck(:range_position)
    assert_equal %w[1.333333333333333333 1.222222222222222222 1.148148148148148148].map(&:to_d),
                 records.pluck(:value)
  end

  test '.bulk_create_interval works with different durations and intervals' do
    asset_pair = asset_pairs(:atomusd)
    duration = 2.days
    interval = 10

    assert_difference -> { SmoothedMovingAverage.where(asset_pair:, interval:).by_duration(duration).count } do
      SmoothedMovingAverage.bulk_create_interval(asset_pair: asset_pair, duration: duration, interval: interval)
    end
  end

  test '.bulk_create, for OHLC duration and intervals' do
    asset_pair = asset_pairs(:atomusd)
    duration = 1.day

    SmoothedMovingAverage.expects(:bulk_create_interval).with(asset_pair:, duration:, interval: 16)
    SmoothedMovingAverage.expects(:bulk_create_interval).with(asset_pair:, duration:, interval: 19)
    SmoothedMovingAverage.expects(:bulk_create_interval).with(asset_pair:, duration:, interval: 25)
    SmoothedMovingAverage.expects(:bulk_create_interval).with(asset_pair:, duration:, interval: 28)

    SmoothedMovingAverage.bulk_create(asset_pair:, duration:)
  end

  test '.with_generated_intervals, returns records only where all 4 intervals exist for the same combination' do
    asset_pair = asset_pairs(:atomusd)
    iso8601_duration = 'P1D'

    Ohlc.create!(asset_pair:, high: 1, low: 2, open: 3, close: 4, volume: 1, iso8601_duration:, range_position: 1)
    Ohlc.create!(asset_pair:, high: 1, low: 2, open: 3, close: 4, volume: 1, iso8601_duration:, range_position: 2)

    complete_records = [
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 16, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 19, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 25, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 28, value: 10.0)
    ]

    # Create only 3 intervals for range_position 2 (missing interval 28)
    SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 2, interval: 16, value: 10.0)
    SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 2, interval: 19, value: 10.0)
    SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 2, interval: 25, value: 10.0)

    queried_records = SmoothedMovingAverage.with_generated_intervals.order(:interval)

    assert_equal complete_records, queried_records
  end

  test '.with_generated_intervals, works with multiple complete sets' do
    asset_pair = asset_pairs(:atomusd)
    iso8601_duration = 'P1D'

    Ohlc.create!(asset_pair:, high: 1, low: 2, open: 3, close: 4, volume: 1, iso8601_duration:, range_position: 1)
    Ohlc.create!(asset_pair:, high: 1, low: 2, open: 3, close: 4, volume: 1, iso8601_duration:, range_position: 2)

    complete_records = [
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 16, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 19, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 25, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 1, interval: 28, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 2, interval: 16, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 2, interval: 19, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 2, interval: 25, value: 10.0),
      SmoothedMovingAverage.create!(asset_pair:, iso8601_duration:, range_position: 2, interval: 28, value: 10.0)
    ]

    queried_records = SmoothedMovingAverage.with_generated_intervals.order(:range_position, :interval).to_a

    assert_equal complete_records, queried_records
  end
end
