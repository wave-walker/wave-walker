# frozen_string_literal: true

class TradeImportSchedulerJob < ApplicationJob
  queue_as :critical

  def perform
    AssetPair.importing.find_in_batches(batch_size: 100) do |pairs|
      jobs = pairs.map { |pair| TradeImportJob.new(pair) }
      ActiveJob.perform_all_later(jobs)
    end
  end
end
