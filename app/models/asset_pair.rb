# frozen_string_literal: true

class AssetPair < ApplicationRecord
  has_many :trades, dependent: :restrict_with_error
  has_many :backtests, dependent: :destroy

  after_create :create_backtests

  scope :importing, -> { where(importing: true) }
  scope :pending, -> { where(importing: false) }
  scope :usd, -> { where(quote: 'ZUSD') }

  def missing_on_exchange? = missing_on_exchange_at.present?

  def imported_until
    Time.zone.at(0, Integer(trade_cursor, 10), :nanosecond) if trade_cursor
  end

  def recent_trades? = trade_cursor.present? && imported_until >= 1.hour.ago

  def import = update!(importing: true)
  def disable_import = update!(importing: false)

  def import_trade_page(page, cursor:)
    rows = page.reject { |trade| trade.id.zero? }
               .map { |trade| trade.to_h.merge(asset_pair_id: id) }
    return if rows.empty?

    transaction do
      insert_trades(rows)
      update!(trade_cursor: cursor)
    end
  end

  def reset_backtests
    ActiveRecord::Base.transaction do
      backtests.destroy_all
      create_backtests
    end
  end

  private

  def insert_trades(rows)
    inserted = Trade.insert_all(rows, returning: %w[id]) # rubocop:disable Rails/SkipsModelValidations
    skipped = rows.size - inserted.length
    return if skipped.zero?

    # Kraken can repeat the previous page's final trade at the start of this page.
    return if skipped == 1 && inserted.rows.exclude?([rows.first.fetch(:id)])

    Rails.logger.warn("Skipped #{skipped} duplicate trades for asset pair #{id} at cursor #{trade_cursor}")
  end

  def create_backtests
    Ohlc.durations.each do |duration|
      Backtest.create!(
        asset_pair: self,
        duration:
      )
    end
  end
end
