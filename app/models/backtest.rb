# frozen_string_literal: true

class Backtest < ApplicationRecord
  include DurationConcern

  BACKTEST_FUND = 10_000

  belongs_to :asset_pair

  has_many :smoothed_trends, foreign_key: %i[asset_pair_id iso8601_duration],
                             dependent: nil, inverse_of: false
  has_many :backtest_trades, -> { order(range_position: :desc) },
           foreign_key: %i[asset_pair_id iso8601_duration],
           dependent: :destroy,
           inverse_of: :backtest

  before_create do
    self.usd_volume    = BACKTEST_FUND
    self.current_value = BACKTEST_FUND
  end

  def new_smoothed_trends = smoothed_trends.where(range_position: next_range_position..)
  def percentage_change = (current_value - BACKTEST_FUND) / BACKTEST_FUND * 100

  def total_fees
    return backtest_trades.sum(&:fee) if backtest_trades.loaded?

    backtest_trades.sum(:fee)
  end

  def fee_percentage = total_fees * 100 / BACKTEST_FUND

  def total_slippage
    return backtest_trades.sum(&:slippage_cost) if backtest_trades.loaded?

    backtest_trades.reorder(nil).find_each.sum(&:slippage_cost)
  end

  def total_execution_costs = total_fees + total_slippage
  def slippage_percentage = total_slippage * 100 / BACKTEST_FUND
  def execution_cost_percentage = total_execution_costs * 100 / BACKTEST_FUND

  def trade_performance(batch_size: 500)
    cursor = %i[executed_at range_position asset_pair_id iso8601_duration]
    trades = backtest_trades.reorder(nil).find_each(cursor:, batch_size:)
    TradePerformance.new(trades)
  end

  private

  def next_range_position = last_range_position + 1
end
