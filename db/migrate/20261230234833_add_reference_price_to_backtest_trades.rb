# frozen_string_literal: true

class AddReferencePriceToBacktestTrades < ActiveRecord::Migration[8.1]
  def change
    add_column :backtest_trades, :reference_price, :decimal, null: false # rubocop:disable Rails/NotNullColumn
  end
end
