# frozen_string_literal: true

require 'test_helper'

class TradeImportJobTest < ActiveJob::TestCase
  test 'imports ETHUSD trades returned under the Kraken asset codes' do
    pair = asset_pairs(:atomusd)
    pair.update!(name: 'ETHUSD', name_on_exchange: 'XETHZUSD', base: 'XETH')
    trade = ['1582.05000', '0.31601300', 1_798_642_213.457093, 's', 'l', '', 71_668_777]
    stub_request(:get, 'https://api.kraken.com/0/public/Trades')
      .with(query: { pair: 'XETHZUSD', since: '0', count: 1000 })
      .to_return_json(body: { error: [], result: { 'XETHZUSD' => [trade], last: '1798642213457093038' } })

    TradeImportJob.perform_now(pair)

    assert_equal [pair.id, 71_668_777], pair.trades.sole.id
    assert_equal '1798642213457093038', pair.reload.trade_cursor
  end

  test 'disables imports for a pair Kraken no longer recognizes' do
    pair = asset_pairs(:atomusd)
    stub_request(:get, 'https://api.kraken.com/0/public/Trades')
      .with(query: { pair: 'ATOMUSD', since: '0', count: 1000 })
      .to_return_json(body: { error: ['EQuery:Invalid asset pair'] })

    TradeImportJob.perform_now(pair)

    assert_not pair.reload.importing?
  end

  test 'starts at zero when existing trades have no saved progress' do
    pair = asset_pairs(:atomusd)
    pair.trades.create!(id: [pair.id, 1], price: 1, volume: 1, action: 'buy', order_type: 'market', misc: '')
    Kraken.expects(:trades).with(pair: 'ATOMUSD', since: '0').returns(Kraken::TradesResponse.new([], '0'))

    TradeImportJob.perform_now(pair)
  end

  test 'a delayed continuation respects progress saved by another import' do
    pair = asset_pairs(:atomusd)
    skipped = Array.new(Kraken::TRADE_PAGE_SIZE, Kraken::Trade.new(1, 1, 1, 'b', 'l', '', 0))
    Kraken.expects(:trades).twice.returns(Kraken::TradesResponse.new(skipped, '1'),
                                          Kraken::TradesResponse.new(skipped, '2'))
    stub_const(TradeImportJob, :PAGES_PER_RUN, 2) { TradeImportJob.perform_now(pair) }
    pair.import_trade_page([Kraken::Trade.new(1, 1, 3, 'b', 'l', '', 1)], cursor: '10')

    Kraken.expects(:trades).with(pair: 'ATOMUSD', since: '10').returns(Kraken::TradesResponse.new([], '10'))
    perform_enqueued_jobs
  end

  test 'resumes past full pages of zero IDs without marking the pair as imported' do
    pair = asset_pairs(:atomusd)
    skipped = Array.new(Kraken::TRADE_PAGE_SIZE, Kraken::Trade.new(1, 1, 1, 'b', 'l', '', 0))
    Kraken.expects(:trades).with(pair: 'ATOMUSD', since: '0').returns(Kraken::TradesResponse.new(skipped, '1'))
    Kraken.expects(:trades).with(pair: 'ATOMUSD', since: '1').returns(Kraken::TradesResponse.new(skipped, '2'))

    stub_const(TradeImportJob, :PAGES_PER_RUN, 2) { TradeImportJob.perform_now(pair) }

    assert_equal '0', pair.reload.trade_cursor
    trade = Kraken::Trade.new(1, 1, 3, 'b', 'l', '', 1)
    Kraken.expects(:trades).with(pair: 'ATOMUSD', since: '2').returns(Kraken::TradesResponse.new([trade], '3'))
    perform_enqueued_jobs
    assert_equal '3', pair.reload.trade_cursor
  end

  test 'stops between pages when an import is disabled' do
    pair = asset_pairs(:atomusd)
    trades = Array.new(1000) { |i| Kraken::Trade.new(1, 1, i, 'b', 'l', '', i + 1) }
    Kraken.expects(:trades).with do |**_params|
      pair.disable_import
      true
    end.returns(Kraken::TradesResponse.new(trades, '1001'))

    assert_no_enqueued_jobs { TradeImportJob.perform_now(pair) }
    assert_equal '1001', pair.reload.trade_cursor
    TradeImportJob.perform_now(pair)
  end

  test 'yields at the page limit and resumes on low from the committed cursor' do
    pair = asset_pairs(:atomusd)
    page_count = TradeImportJob::PAGES_PER_RUN
    page_size = 2
    stub_const(Kraken, :TRADE_PAGE_SIZE, page_size) do
      page_count.times do |page|
        trades = Array.new(page_size) do |offset|
          id = (page * page_size) + offset + 1
          Kraken::Trade.new(1, 1, page, 'b', 'l', '', id)
        end
        Kraken.expects(:trades).with(pair: 'ATOMUSD', since: page.to_s)
              .returns(Kraken::TradesResponse.new(trades, (page + 1).to_s))
      end

      TradeImportJob.perform_now(pair)
    end

    assert_equal page_count * page_size, pair.trades.count
    assert_equal page_count.to_s, pair.reload.trade_cursor
    assert_enqueued_with(job: TradeImportJob, args: [pair], queue: 'low')
    Kraken.expects(:trades).with(pair: 'ATOMUSD', since: page_count.to_s)
          .returns(Kraken::TradesResponse.new([], (page_count + 1).to_s))
    perform_enqueued_jobs
    assert_equal page_count.to_s, pair.reload.trade_cursor
    assert_no_enqueued_jobs
  end

  test 'schedules only pairs with recent trades on critical' do
    pair = asset_pairs(:atomusd)
    assert_enqueued_jobs 1 do
      TradeImportSchedulerJob.perform_now
    end
    assert_enqueued_with(job: TradeImportJob, args: [pair], queue: 'low')

    trade = Kraken::Trade.new(1, 1, 5.minutes.ago.to_i, 'b', 'l', '', 1)
    Kraken.expects(:trades).returns(Kraken::TradesResponse.new([trade], (trade.created_at.to_i * 1_000_000_000).to_s))
    perform_enqueued_jobs
    asset_pairs(:btcusd).update!(importing: true, trade_cursor: (2.hours.ago.to_i * 1_000_000_000).to_s)

    TradeImportSchedulerJob.perform_now

    assert_enqueued_with(job: TradeImportJob, args: [pair], queue: 'critical')
    assert_enqueued_with(job: TradeImportJob, args: [asset_pairs(:btcusd)], queue: 'low')
  end

  test '#perform, should import trades with correct params' do
    asset_pair = asset_pairs(:atomusd)
    trades = [Kraken::Trade.new(1, 2, 3, 's', 'l', 'foo bar', 7)]

    Kraken.expects(:trades).with(pair: 'ATOMUSD', since: '0').returns(Kraken::TradesResponse.new(trades, 1))

    assert_changes(-> { asset_pair.trades.count }, 1) { TradeImportJob.perform_now(asset_pair) }

    trade = Trade.find_by!(asset_pair_id: asset_pairs(:atomusd).id, id: 7)

    assert_equal asset_pairs(:atomusd).id, trade.asset_pair_id
    assert_equal 1, trade.price
    assert_equal 2, trade.volume
    assert_equal Time.zone.at(3), trade.created_at
    assert_equal 'sell', trade.action
    assert_equal 'limit', trade.order_type
    assert_equal 'foo bar', trade.misc
  end

  test '#perform, should retry on Kraken::TooManyRequests' do
    Kraken.stubs(:trades).raises(Kraken::RateLimitExceeded)

    assert_enqueued_with(job: TradeImportJob) do
      TradeImportJob.perform_now(asset_pairs(:atomusd))
    end
  end

  test '#perform, skips zero IDs without recording progress' do
    asset_pair = asset_pairs(:atomusd)
    trades = [Kraken::Trade.new(1, 2, 3, 's', 'l', 'foo bar', 0)]

    assert_no_changes -> { Trade.count } do
      Kraken.expects(:trades).returns(Kraken::TradesResponse.new(trades, '7'))
      TradeImportJob.perform_now(asset_pair)
    end
    assert_equal '0', asset_pair.reload.trade_cursor
  end

  test 'keeps the original trade when Kraken repeats it at the page boundary' do
    asset_pair = asset_pairs(:atomusd)

    Trade.create!(
      id: [asset_pair.id, 1],
      price: 1,
      volume: 1,
      action: 'buy',
      order_type: 'market',
      misc: 'foo bar'
    )

    trades = [
      Kraken::Trade.new(1, 2, 3, 's', 'l', 'foo bar', 1),
      Kraken::Trade.new(1, 2, 3, 's', 'l', 'foo bar', 2)
    ]

    assert_difference 'asset_pair.trades.count', 1 do
      Kraken.expects(:trades).returns(Kraken::TradesResponse.new(trades, '7'))
      TradeImportJob.perform_now(asset_pair)
    end
    assert_equal 1, Trade.find([asset_pair.id, 1]).volume
    assert_equal '7', asset_pair.reload.trade_cursor
  end

  test 'warns when a page repeats trades beyond the first one' do
    pair = asset_pairs(:atomusd)
    trades = [1, 2].map { |id| Kraken::Trade.new(1, 2, 3, 's', 'l', '', id) }
    pair.import_trade_page(trades, cursor: '7')
    Rails.logger.expects(:warn).with(regexp_matches(/Skipped 2 duplicate trades/))
    Kraken.expects(:trades).returns(Kraken::TradesResponse.new(trades, '8'))

    TradeImportJob.perform_now(pair)

    assert_equal '8', pair.reload.trade_cursor
  end

  test '#perform, records the import progress' do
    freeze_time

    trades = [Kraken::Trade.new(1, 2, 3, 's', 'l', 'foo bar', 1)]
    asset_pair = asset_pairs(:atomusd)

    assert_changes -> { asset_pair.reload.imported_until }, to: Time.zone.at(3, 123_456_789, :nanosecond) do
      Kraken.expects(:trades).returns(Kraken::TradesResponse.new(trades, '3123456789'))
      TradeImportJob.perform_now(asset_pair)
    end
  end
end
