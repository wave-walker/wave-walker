# frozen_string_literal: true

class TradeImportJob < ApplicationJob
  include ActiveJob::Continuable

  PAGES_PER_RUN = 2

  queue_as { arguments.first.recent_trades? ? :critical : :low }
  limits_concurrency key: ->(pair) { pair }, on_conflict: :discard

  self.resume_options = { wait: 2.seconds, queue: :low }
  self.resume_errors_after_advancing = false

  retry_on Kraken::RateLimitExceeded, wait: 15.seconds, attempts: 10

  def perform(pair)
    return unless pair.importing?

    step :import do |step|
      pages = trade_pages(pair, step)
      pages.each_with_index do |page, index|
        pair.import_trade_page(page.trades, cursor: page.cursor)
        break if page.last_page? || !pair.reload.importing?

        step.set!(page.cursor)
        interrupt!(reason: :page_limit) if index + 1 == PAGES_PER_RUN
      end
    end
  end

  private

  def trade_pages(pair, step)
    KrakenTradesEnumerator.call(pair, cursor: pair.trade_cursor || step.cursor)
  end
end
