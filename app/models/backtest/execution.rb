# frozen_string_literal: true

class Backtest
  class Execution
    DELAY = 5.seconds

    def initialize(backtest)
      @backtest = backtest
      @portfolio = Portfolio.new(backtest)
    end

    def trades_for(trends)
      trades = trends.select(&:signal?).filter_map do |signal|
        trade = fill_before(signal.range_position)
        replace_signal(signal)
        trade
      end
      trades << fill_before(next_position(trends.last)) if backtest.pending_signal_position
      trades.compact
    end

    private

    attr_reader :backtest, :portfolio

    def replace_signal(signal)
      action = signal.bullish? ? :buy : :sell
      backtest.pending_signal_position = portfolio.actionable?(action) ? signal.range_position : nil
    end

    def next_position(last_trend)
      return unless last_trend

      backtest.smoothed_trends.where(range_position: (last_trend.range_position + 1)..)
              .minimum(:range_position)
    end

    def generated_at(position)
      OhlcRangeValue.new(position:, duration: backtest.duration).end + DELAY
    end

    def first_trade(position, deadline)
      trades = backtest.asset_pair.trades.in_market_order.where('created_at > ?', generated_at(position))
      trades = trades.where(created_at: ...generated_at(deadline)) if deadline
      trades.select(:price, :created_at).first
    end

    def fill_before(deadline)
      range_position = backtest.pending_signal_position
      return unless range_position

      market_trade = first_trade(range_position, deadline)
      return unless market_trade

      backtest.pending_signal_position = nil
      action = backtest.token_volume.zero? ? :buy : :sell
      portfolio.execute(market_trade:, range_position:, action:)
    end
  end
end
