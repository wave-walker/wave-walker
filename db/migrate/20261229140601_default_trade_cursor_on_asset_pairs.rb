# frozen_string_literal: true

class DefaultTradeCursorOnAssetPairs < ActiveRecord::Migration[8.1]
  def change
    change_column_default :asset_pairs, :trade_cursor, from: nil, to: '0'
    change_column_null :asset_pairs, :trade_cursor, false, '0'
  end
end
