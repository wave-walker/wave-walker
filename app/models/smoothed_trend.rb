# frozen_string_literal: true

class SmoothedTrend < ApplicationRecord
  include DurationConcern
  include RangeConcern

  belongs_to :asset_pair
  belongs_to :ohlc, foreign_key: %i[asset_pair_id iso8601_duration range_position],
                    inverse_of: :smoothed_trend

  enum :trend, { bearish: 'bearish', neutral: 'neutral', bullish: 'bullish' }

  SMMA_INTERVALS = { fast: 16, medium_fast: 19, medium_slow: 25, slow: 28 }.freeze

  scope :recent_daily_flips, -> { by_duration_before(1.day, 1.week.ago).where(flip: true) }
  scope :by_duration_before, lambda { |duration, time|
    by_duration(duration).where(range_position: OhlcRangeValue.at(duration:, time:).position...)
  }

  def signal? = flip? && (bullish? || neutral?)

  def self.bulk_create_for_duration(asset_pair:, duration:, batch_size: BulkQuery::DEFAULT_BATCH_SIZE)
    query = BulkQuery.new(asset_pair:, duration:, batch_size:)
    return if query.empty?

    builder = BulkBuilder.new(previous_trend: query.last_trend&.trend)

    query.each_batch do |batch|
      records = builder.build_records(batch, asset_pair:, duration:)
      insert_all!(records) if records.any? # rubocop:disable Rails/SkipsModelValidations
    end
  end
end
