# frozen_string_literal: true

class Ohlc < ApplicationRecord
  DURATIONS = [1.hour, 4.hours, 8.hours, 1.day, 2.days, 1.week].freeze

  GENERATION_DELAY = 10.seconds

  include DurationConcern
  include RangeConcern

  belongs_to :asset_pair

  has_one :smoothed_trend, foreign_key: %i[asset_pair_id iso8601_duration range_position],
                           dependent: :restrict_with_exception,
                           inverse_of: :ohlc
  has_one :backtest_trade, foreign_key: %i[asset_pair_id iso8601_duration range_position],
                           dependent: :restrict_with_exception,
                           inverse_of: :ohlc

  def self.generation_cutoff(asset_pair) = asset_pair.imported_until - GENERATION_DELAY

  def hl2 = (high + low) / 2

  def previous_ohlcs
    self.class.where(range_position: ...range_position, asset_pair:, iso8601_duration:)
        .order(range_position: :desc)
  end
end
