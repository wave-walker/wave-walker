# frozen_string_literal: true

class RemoveImportedUntilFromAssetPairs < ActiveRecord::Migration[8.1]
  def change
    remove_column :asset_pairs, :imported_until, :datetime
  end
end
