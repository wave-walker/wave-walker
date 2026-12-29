# frozen_string_literal: true

require 'test_helper'

class TriggerOhlcGenerationJobTest < ActiveJob::TestCase
  test 'enqueues OHLC creation for importing pairs with trades' do
    atomusd = asset_pairs(:atomusd)
    btcusd = asset_pairs(:btcusd)
    btcusd.import
    trade = Kraken::Trade.new(1, 1, 3, 'b', 'l', '', 1)
    [atomusd, btcusd].each { |pair| pair.import_trade_page([trade], cursor: '3000000000') }

    atomusd.import_trade_page([Kraken::Trade.new(1, 1, 4, 'b', 'l', '', 2)], cursor: '4000000000')

    TriggerOhlcGenerationJob.perform_now
    assert_enqueued_jobs 2 * Ohlc.durations.size, only: OhlcJob

    Ohlc.durations.each do |duration|
      assert_enqueued_with(job: OhlcJob, args: [{ asset_pair: atomusd, duration: }])
      assert_enqueued_with(job: OhlcJob, args: [{ asset_pair: btcusd, duration: }])
    end
  end

  test 'skips pairs after an empty initial page' do
    pair = asset_pairs(:atomusd)
    pair.import_trade_page([], cursor: '0')
    assert_equal '0', pair.reload.trade_cursor

    assert_no_enqueued_jobs do
      TriggerOhlcGenerationJob.perform_now
    end
  end
end
