# frozen_string_literal: true

class TradeImportJob < ApplicationJob
  include ActiveJob::Continuable

  PAGES_PER_RUN = 25

  queue_as { arguments.first.recent_trades? ? :critical : :low }
  limits_concurrency key: ->(pair) { pair }, on_conflict: :discard

  self.resume_options = { wait: 2.seconds, queue: :low }
  self.resume_errors_after_advancing = false

  retry_on Kraken::RateLimitExceeded, wait: 15.seconds, attempts: 10

  def perform(pair)
    return unless pair.importing?

    step(:import, start: pair.trade_cursor) { |step| import_pages(pair, step) }
  rescue Kraken::InvalidAssetPair
    pair.disable_import
  end

  private

  def import_pages(pair, step)
    PAGES_PER_RUN.times do
      cursor = [pair.trade_cursor, step.cursor].max_by(&:to_i)
      page = Kraken.trades(pair: pair.name_on_exchange, since: cursor)
      pair.import_trade_page(page.trades, cursor: page.cursor)
      return if page.last_page? || !pair.reload.importing?

      step.set!(page.cursor)
    end
    interrupt!(reason: :page_limit)
  end
end
