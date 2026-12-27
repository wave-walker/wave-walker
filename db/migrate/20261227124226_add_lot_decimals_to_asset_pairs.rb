# frozen_string_literal: true

class AddLotDecimalsToAssetPairs < ActiveRecord::Migration[8.1]
  def change
    add_column :asset_pairs, :lot_decimals, :integer
    change_column_null :asset_pairs, :lot_decimals, false
  end
end
