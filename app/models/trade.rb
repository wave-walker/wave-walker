# frozen_string_literal: true

class Trade < ApplicationRecord
  belongs_to :asset_pair

  scope :in_market_order, -> { order(:created_at, :id) }
end
