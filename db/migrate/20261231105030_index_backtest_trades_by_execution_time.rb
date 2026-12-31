# frozen_string_literal: true

class IndexBacktestTradesByExecutionTime < ActiveRecord::Migration[8.1]
  def change
    add_index :backtest_trades, %i[asset_pair_id iso8601_duration executed_at range_position],
              name: :index_backtest_trades_on_execution_order
  end
end
