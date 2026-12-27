# frozen_string_literal: true

class Backtest
  class Portfolio
    def initialize(backtest)
      @backtest = backtest
    end

    def execute(ohlc:, action:)
      return if action == :buy && !can_buy?
      return if action == :sell && backtest.token_volume.zero?

      trade = BacktestTradeBuilder.build(ohlc:, backtest:, action:)
      return if trade[:volume].zero?

      trade[:settled_value] = settle(**trade)
      trade
    end

    private

    attr_reader :backtest

    def can_buy?
      backtest.usd_volume.positive? && backtest.token_volume.zero?
    end

    def settle(action:, volume:, price:, fee:, **)
      gross = (volume * price).round(backtest.asset_pair.cost_decimals)
      return sell(volume, gross - fee) if action == :sell

      backtest.usd_volume -= gross + fee
      backtest.token_volume += volume
      gross
    end

    def sell(volume, proceeds)
      backtest.usd_volume += proceeds
      backtest.token_volume -= volume
      proceeds
    end
  end
end
