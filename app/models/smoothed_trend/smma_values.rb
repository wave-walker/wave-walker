# frozen_string_literal: true

class SmoothedTrend
  class SmmaValues
    attr_reader :fast, :medium_fast, :medium_slow, :slow

    def initialize(fast:, medium_fast:, medium_slow:, slow:)
      @fast = fast
      @medium_fast = medium_fast
      @medium_slow = medium_slow
      @slow = slow
    end

    def self.from_array(smmas)
      by_interval = smmas.index_by(&:interval)
      new(**SMMA_INTERVALS.transform_values { |interval| by_interval[interval]&.value })
    end

    def complete?
      [fast, medium_fast, medium_slow, slow].all? { |v| !v.nil? }
    end
  end
end
