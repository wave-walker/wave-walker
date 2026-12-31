# frozen_string_literal: true

class BacktestsController < ApplicationController
  def index
    @backtests = Backtest.joins(:asset_pair)
                         .merge(AssetPair.importing)
                         .order(current_value: :desc)
  end

  def show
    @backtest = Backtest.find(params.extract_value(:id))
    render locals: { report: @backtest.trade_performance(page: params.permit(:page)[:page].to_i) }
  end
end
