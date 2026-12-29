# frozen_string_literal: true

class BacktestService
  def self.call(**) = new(**).call

  def initialize(backtest:, smoothed_trends:)
    @backtest = backtest
    @smoothed_trends = smoothed_trends
  end

  def call
    ActiveRecord::Base.transaction do
      BacktestTrade.insert_all!(trades) # rubocop:disable Rails/SkipsModelValidations
      backtest.update!(last_range_position:, current_value:)
    end
  end

  private

  attr_reader :backtest, :smoothed_trends

  def last_range_position = smoothed_trends.last&.range_position || backtest.last_range_position
  def last_price = (smoothed_trends.last || backtest.smoothed_trends.last).ohlc.close
  def current_value = backtest.usd_volume + (backtest.token_volume * last_price)

  def trades = Backtest::Execution.new(backtest).trades_for(smoothed_trends)
end
