# frozen_string_literal: true

class RestoreOhlcStatusesView < ActiveRecord::Migration[8.1]
  def change
    create_view :ohlc_statuses, version: 1
  end
end
