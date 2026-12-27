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

  def last_range_position = smoothed_trends.last.range_position
  def last_price = smoothed_trends.last.ohlc.close
  def current_value = backtest.usd_volume + (backtest.token_volume * last_price)

  def trades
    portfolio = Backtest::Portfolio.new(backtest)
    smoothed_trends.filter(&:flip?).filter_map do |smoothed_trend|
      next unless smoothed_trend.bullish? || smoothed_trend.neutral?

      action = smoothed_trend.bullish? ? :buy : :sell
      portfolio.execute(ohlc: smoothed_trend.ohlc, action:)
    end
  end
end
