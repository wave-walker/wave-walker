# frozen_string_literal: true

require 'test_helper'

class BacktestRankingsTest < ActionDispatch::IntegrationTest
  test 'tied backtests keep distinct ranks across pages' do
    9.times do |i|
      pair = asset_pairs(:atomusd).dup
      pair.update!(name: "PAIR#{i}", name_on_exchange: "PAIR#{i}")
    end

    get backtests_path

    assert_select 'p', text: /Rank: 51 /, count: 0
    assert_select 'p', text: /Rank: 50 PAIR8 \(1H\)/

    get backtests_path, params: { page: 2 }

    assert_select 'p', text: /Rank: 51 PAIR8 \(4H\)/
  end
end
