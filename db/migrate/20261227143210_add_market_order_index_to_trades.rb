# frozen_string_literal: true

class AddMarketOrderIndexToTrades < ActiveRecord::Migration[8.1]
  def change
    add_index :trades, %i[asset_pair_id created_at id]
  end
end
