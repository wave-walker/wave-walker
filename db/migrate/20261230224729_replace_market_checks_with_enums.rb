# frozen_string_literal: true

class ReplaceMarketChecksWithEnums < ActiveRecord::Migration[8.1]
  CANDLE_KEY = %i[asset_pair_id iso8601_duration range_position].freeze
  CANDLE_REFERENCES = %i[backtest_trades smoothed_moving_averages smoothed_trends].freeze

  def change
    drop_view :ohlc_statuses, revert_to_version: 1
    CANDLE_REFERENCES.each do |table|
      remove_foreign_key table, :ohlcs, column: CANDLE_KEY, primary_key: CANDLE_KEY
    end

    replace_checks :iso8601_duration, %w[PT1H PT4H PT8H P1D P2D P1W], %i[ohlcs backtests] + CANDLE_REFERENCES
    replace_checks :trade_action, %w[buy sell], %i[trades backtest_trades], column: :action
    replace_checks :order_type, %w[market limit], %i[trades]
    replace_checks :trend, %w[bearish neutral bullish], %i[smoothed_trends]

    CANDLE_REFERENCES.each do |table|
      add_foreign_key table, :ohlcs, column: CANDLE_KEY, primary_key: CANDLE_KEY
    end
    create_view :ohlc_statuses, version: 1
  end

  private

  def replace_checks(type, values, tables, column: type)
    create_enum type, values
    tables.each do |table|
      reversible do |dir|
        dir.up do
          check = connection.check_constraints(table).select { it.expression.match?(/\b#{column}\b/) }.sole
          remove_check_constraint table, name: check.name
          change_column table, column, :enum, enum_type: type, cast_as: :enum
        end
        dir.down do
          change_column table, column, :string, cast_as: :string
          add_check_constraint table, "#{column} IN (#{values.map { connection.quote(it) }.join(', ')})"
        end
      end
    end
  end
end
