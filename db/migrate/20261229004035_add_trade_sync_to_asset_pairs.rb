# frozen_string_literal: true

class AddTradeSyncToAssetPairs < ActiveRecord::Migration[8.1]
  def change
    add_column :asset_pairs, :trade_cursor, :string
  end
end
