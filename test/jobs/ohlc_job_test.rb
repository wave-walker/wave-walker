# frozen_string_literal: true

require 'test_helper'

class OhlcJobTest < ActiveJob::TestCase
  test '#concurrency_key, is unique for asset pair and duration' do
    asset_pair = asset_pairs(:atomusd)
    job = OhlcJob.perform_later(asset_pair:, duration: 1.hour)

    assert_equal "OhlcJob/#{asset_pair.id}-3600", job.concurrency_key
  end

  test '#perform, creates the inital OHLC' do
    asset_pair = asset_pairs(:atomusd)
    asset_pair.update!(trade_cursor: (Time.current.to_i * 1_000_000_000).to_s)

    Trade.create!(
      id: [asset_pair.id, 1],
      price: 1, volume: 1, action: 'buy',
      order_type: 'market', misc: '',
      created_at: 2.hours.ago
    )

    Trade.create!(
      id: [asset_pair.id, 2],
      price: 1, volume: 1, action: 'buy',
      order_type: 'market', misc: '',
      created_at: 1.hour.ago
    )

    assert_difference 'Ohlc.count', 2 do
      OhlcJob.perform_now(asset_pair:, duration: 1.hour)
    end
  end

  test '#on_complete, enqueues the ohlc analyzer job' do
    asset_pair = asset_pairs(:atomusd)
    range = OhlcRangeValue.at(duration: 1.hour, time: Time.current)
    enumerator = [[[range], range.next.position]].to_enum

    OhlcRangesEnumerator.stubs(:call).returns(enumerator)
    OhlcService.stubs(:call)

    assert_enqueued_with(
      job: OhlcAnalyzeJob,
      args: [{ asset_pair:, duration: 1.hour }]
    ) do
      OhlcJob.perform_now(asset_pair:, duration: 1.hour)
    end
  end
end
