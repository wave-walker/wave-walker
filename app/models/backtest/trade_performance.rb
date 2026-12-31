# frozen_string_literal: true

class Backtest
  class TradePerformance
    EXECUTIONS_PER_PAGE = 100

    attr_reader :round_trips, :open_position, :wins, :losses, :break_even, :winning_profit, :total_losses,
                :executions, :fees, :slippage

    def initialize(trades, positions: 1..EXECUTIONS_PER_PAGE)
      @positions = positions
      @round_trips = []
      @executions = []
      @wins = @losses = @break_even = 0
      @winning_profit = @total_losses = @fees = @slippage = 0.to_d
      @valid = true
      trades.each_with_index { |trade, index| record(trade, index + 1) }
    end

    def execution_costs = fees + slippage
    def capital_percentage(amount) = amount * 100 / BACKTEST_FUND
    def valid? = @valid
    def closed = wins + losses + break_even
    def net_profit = winning_profit + total_losses
    def win_rate = closed.positive? ? wins.to_d * 100 / closed : nil
    def average_win = wins.positive? ? winning_profit / wins : nil
    def average_loss = losses.positive? ? total_losses / losses : nil
    def profit_factor = losses.positive? ? winning_profit / total_losses.abs : nil

    private

    def record(trade, position)
      visible = @positions.cover?(position)
      executions << trade if visible
      @fees += trade.fee
      @slippage += trade.slippage_cost
      @valid &&= consistent?(trade)
      return unless valid?

      trade.buy? ? @open_position = trade : close_position(trade, visible)
    end

    def consistent?(trade)
      return false unless trade.settled_value && trade.volume.positive?
      return open_position.nil? if trade.buy?

      trade.sell? && open_position&.volume == trade.volume
    end

    def close_position(sale, visible)
      trip = RoundTrip.new(open_position, sale)
      round_trips << trip if visible
      @open_position = nil
      classify(trip.profit)
    end

    def classify(profit)
      if profit.positive?
        @wins += 1
        @winning_profit += profit
      elsif profit.negative?
        @losses += 1
        @total_losses += profit
      else
        @break_even += 1
      end
    end
  end
end
