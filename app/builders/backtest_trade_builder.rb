# frozen_string_literal: true

class BacktestTradeBuilder
  SLIPPAGE = BigDecimal('0.02')
  FEE = BigDecimal('0.02')

  def self.build(**) = new(**).build

  def initialize(market_trade:, range_position:, backtest:, action:)
    @market_trade = market_trade
    @range_position = range_position
    @action = action
    @backtest = backtest
  end

  def build
    {
      asset_pair_id:, iso8601_duration:,
      fee:,
      volume:,
      reference_price: market_trade.price,
      price:,
      action:,
      executed_at: market_trade.created_at,
      range_position:
    }
  end

  private

  attr_reader :market_trade, :range_position, :action, :backtest

  def asset_pair_id = backtest.asset_pair_id
  def iso8601_duration = backtest.iso8601_duration
  def buy? = action == :buy
  def cost_decimals = backtest.asset_pair.cost_decimals
  def usd_volume = backtest.usd_volume
  def token_volume = backtest.token_volume

  def volume
    return token_volume unless buy?

    ((usd_volume - fee) / price).floor(backtest.asset_pair.lot_decimals)
  end

  def fee
    basis = buy? ? usd_volume : token_volume * price
    (basis * FEE).round(cost_decimals)
  end

  def price
    return market_trade.price * (1 + SLIPPAGE) if buy?

    market_trade.price * (1 - SLIPPAGE)
  end
end
