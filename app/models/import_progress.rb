# frozen_string_literal: true

class ImportProgress
  WARMUP = SmoothedTrend::SMMA_INTERVALS.values.max

  attr_reader :duration

  def initialize(timeframe:)
    @duration = Ohlc::DURATIONS.find { |value| value.iso8601 == timeframe } || 1.day
  end

  def rows = @rows ||= pairs.map { |pair| Row.new(pair, duration) }

  private

  def pairs
    @pairs ||= AssetPair.importing.order(:name, :id)
                        .select(:id, :name, :trade_cursor, :missing_on_exchange_at, *checkpoints).to_a
  end

  def backtests = Backtest.by_duration(duration)

  def checkpoints
    candles = Ohlc.by_duration(duration)

    [
      checkpoint(Trade, :created_at, :first_trade, :asc),
      checkpoint(Trade, :created_at, :latest_trade),
      checkpoint(candles, :range_position, :candle),
      checkpoint(candles.offset(WARMUP - 1), :range_position, :warmup_candle),
      checkpoint(SmoothedTrend.by_duration(duration), :range_position, :trend),
      checkpoint(backtests, :last_range_position, :backtest),
      checkpoint(backtests, :pending_signal_position, :pending_signal)
    ]
  end

  def checkpoint(scope, column, name, direction = :desc)
    query = scope.where(scope.arel_table[:asset_pair_id].eq(AssetPair.arel_table[:id]))
                 .select(column).order(column => direction).limit(1)
    query.arel.as(name.to_s)
  end

  class Row
    attr_reader :pair, :duration

    def initialize(pair, duration)
      @pair = pair
      @duration = duration
    end

    def latest_trade = Trade.type_for_attribute('created_at').deserialize(pair.latest_trade)
    def candle_close = close_at(pair.candle)
    def trend_close = close_at(pair.trend)
    def backtest_close = close_at(pair.backtest&.nonzero?)

    def status
      return 'Missing on exchange' if pair.missing_on_exchange?
      return 'Awaiting trades' unless latest_trade
      return 'Candles due' if next_close <= Ohlc.generation_cutoff(pair)
      return 'Waiting for close' unless candle_close

      analysis_status
    end

    private

    def analysis_status
      return 'Warming up' unless pair.warmup_candle
      return 'Trend due' if pair.trend != pair.candle
      return 'Backtest due' if pair.backtest != pair.trend || execution_due?

      'Caught up'
    end

    def execution_due?
      pair.pending_signal && latest_trade > close_at(pair.pending_signal) + Backtest::Execution::DELAY
    end

    def first_position
      time = Trade.type_for_attribute('created_at').deserialize(pair.first_trade)
      OhlcRangeValue.at(time:, duration:).position
    end

    def next_close = close_at(pair.candle ? pair.candle + 1 : first_position)

    def close_at(position)
      OhlcRangeValue.new(position:, duration:).end_at if position
    end
  end
end
