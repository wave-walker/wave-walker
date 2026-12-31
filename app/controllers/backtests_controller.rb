# frozen_string_literal: true

class BacktestsController < ApplicationController
  def index
    rankings = Backtest.joins(:asset_pair).merge(AssetPair.importing).preload(:asset_pair)
                       .order(current_value: :desc, asset_pair_id: :asc, iso8601_duration: :asc)
    pagination, backtests = pagy(:offset, rankings, limit: 50)
    render locals: { pagination:, backtests: }
  end

  def show
    @backtest = Backtest.find(params.extract_value(:id))
    pagination = execution_pagination(@backtest.backtest_trades)
    report = @backtest.trade_performance(positions: pagination.from..pagination.to)
    render locals: { report:, pagination: }
  end

  private

  def execution_pagination(trades)
    limit = Backtest::TradePerformance::EXECUTIONS_PER_PAGE
    count = trades.count
    last = [count.ceildiv(limit), 1].max
    page = params.permit(:page)[:page].to_i
    page = last unless page.between?(1, last)
    pagy(:offset, trades, count:, page:, limit:).first
  end
end
