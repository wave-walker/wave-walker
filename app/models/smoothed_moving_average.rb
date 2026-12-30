# frozen_string_literal: true

class SmoothedMovingAverage < ApplicationRecord
  INTERVALS = SmoothedTrend::SMMA_INTERVALS.values.freeze
  DECIMAL_PLACES = 18

  include DurationConcern

  belongs_to :asset_pair

  scope :with_generated_intervals, lambda {
    where(interval: INTERVALS).joins(<<~SQL.squish)
      INNER JOIN (
        #{where(interval: INTERVALS)
            .select(:asset_pair_id, :iso8601_duration, :range_position)
            .group(:asset_pair_id, :iso8601_duration, :range_position)
            .having('COUNT(DISTINCT "interval") = ?', INTERVALS.count)
            .to_sql}
      ) with_generated_intervals
      USING (asset_pair_id, iso8601_duration, range_position)
    SQL
  }

  def self.bulk_create(asset_pair:, duration:)
    INTERVALS.each { |interval| bulk_create_interval(asset_pair:, duration:, interval:) }
  end

  def self.create_initial_sma(asset_pair:, duration:, interval:)
    ohlcs = Ohlc.where(asset_pair:)
                .by_duration(duration)
                .select(:range_position, :high, :low)
                .order(:range_position)
                .limit(interval).to_a

    return if ohlcs.size != interval

    range_position = ohlcs.last.range_position
    value = rounded_average(ohlcs.sum(&:hl2), interval)

    create!(asset_pair:, duration:, range_position:, interval:, value:)
  end

  def self.bulk_create_interval(asset_pair:, duration:, interval:) # rubocop:disable Metrics/AbcSize,Metrics/MethodLength
    start_smma = order(range_position: :desc).find_by(asset_pair:, iso8601_duration: duration.iso8601, interval:) ||
                 create_initial_sma(asset_pair:, duration:, interval:)

    return unless start_smma

    value = start_smma.value

    candles = Ohlc.where(asset_pair:, range_position: (start_smma.range_position + 1)..).by_duration(duration)
    candles = candles.select(:asset_pair_id, :iso8601_duration, :range_position, :high, :low)
    candles.find_in_batches(batch_size: 50) do |batch|
      records = batch.map do |ohlc|
        value = rounded_average((value * (interval - 1)) + ohlc.hl2, interval)

        { asset_pair_id: asset_pair.id, iso8601_duration: duration.iso8601, range_position: ohlc.range_position,
          interval:, value: }
      end
      insert_all! records # rubocop:disable Rails/SkipsModelValidations
    end
  end

  def self.rounded_average(total, interval)
    (total / interval).round(DECIMAL_PLACES, :half_up)
  end
  private_class_method :rounded_average
end
