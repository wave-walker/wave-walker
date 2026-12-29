# frozen_string_literal: true

class Backtest
  class Portfolio
    def initialize(backtest)
      @backtest = backtest
    end

    def actionable?(action)
      action == :buy ? can_buy? : backtest.token_volume.positive?
    end

    def execute(market_trade:, range_position:, action:)
      return unless actionable?(action)

      trade = BacktestTradeBuilder.build(market_trade:, range_position:, backtest:, action:)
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
