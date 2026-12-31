# frozen_string_literal: true

require 'test_helper'

class BacktestLedgerTest < ActionDispatch::IntegrationTest
  test 'the latest ledger page and earlier pages share full-history totals' do
    backtest = backtests(:atom)
    102.times do |i|
      date = Date.new(2022, 12, 1) + i
      backtest.backtest_trades.create!(
        ohlc: ohlcs("atom#{date.strftime('%Y%m%d')}"), action: i.even? ? :buy : :sell,
        settled_value: i.even? ? 100 : 102, volume: 1, fee: 1, price: 100, reference_price: 100,
        executed_at: date.in_time_zone
      )
    end

    get backtest_path(backtest)

    assert_select 'table tbody tr', count: 3
    assert_select 'dd', text: '51'
    assert_includes response.body, 'Total trading fees: $102.00'
    assert_select 'a', text: 'Older executions' do |links|
      get links.first['href']
    end
    assert_select 'table tbody tr', count: 150
    assert_select 'a', text: 'Newer executions'
    assert_includes response.body, 'Total trading fees: $102.00'
  end
end
