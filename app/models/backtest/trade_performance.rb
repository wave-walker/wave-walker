# frozen_string_literal: true

class Backtest
  class TradePerformance
    EXECUTIONS_PER_PAGE = 100

    attr_reader :round_trips, :open_position, :wins, :losses, :break_even, :winning_profit, :total_losses,
                :executions, :fees, :slippage, :page, :pages

    def initialize(trades, page: nil)
      @page = @pages = 1
      @round_trips = []
      @executions = []
      @wins = @losses = @break_even = 0
      @winning_profit = @total_losses = @fees = @slippage = 0.to_d
      @valid = true
      read_pages(trades, page)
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

    def read_pages(trades, requested_page)
      trades.each_slice(EXECUTIONS_PER_PAGE).with_index(1) do |slice, number|
        @pages = number
        unless page == requested_page && number > page
          @page = number
          @executions = slice
          round_trips.clear
        end
        slice.each { |trade| record(trade) }
      end
    end

    def record(trade)
      @fees += trade.fee
      @slippage += trade.slippage_cost
      @valid &&= consistent?(trade)
      return unless valid?

      trade.buy? ? @open_position = trade : close_position(trade)
    end

    def consistent?(trade)
      return false unless trade.settled_value && trade.volume.positive?
      return open_position.nil? if trade.buy?

      trade.sell? && open_position&.volume == trade.volume
    end

    def close_position(sale)
      trip = RoundTrip.new(open_position, sale)
      round_trips << trip if page == pages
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
