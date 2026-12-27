# frozen_string_literal: true

class AddSettledValueToBacktestTrades < ActiveRecord::Migration[8.1]
  def change
    add_column :backtest_trades, :settled_value, :decimal
  end
end
