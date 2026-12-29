# frozen_string_literal: true

class AddPendingSignalPositionToBacktests < ActiveRecord::Migration[8.1]
  def change
    add_column :backtests, :pending_signal_position, :bigint
  end
end
