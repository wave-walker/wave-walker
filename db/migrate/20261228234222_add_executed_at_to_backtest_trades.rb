# frozen_string_literal: true

class AddExecutedAtToBacktestTrades < ActiveRecord::Migration[8.1]
  def change
    add_column :backtest_trades, :executed_at, :datetime
    change_column_null :backtest_trades, :executed_at, false
  end
end
