# frozen_string_literal: true

module Kraken
  TRADE_PAGE_SIZE = 1000
  TRADE_REQUESTS = Concurrent::Map.new

  Trade = Struct.new(:price, :volume, :created_at, :action, :order_type, :misc, :id) do
    def initialize(*)
      super
      self.created_at = Time.zone.at(created_at.to_f)
      self.action = { 'b' => 'buy', 's' => 'sell' }.fetch(action)
      self.order_type = { 'm' => 'market', 'l' => 'limit' }.fetch(order_type)
    end
  end

  TradesResponse = Struct.new(:trades, :cursor) do
    def last_page?
      trades.count != TRADE_PAGE_SIZE
    end
  end

  class Error < StandardError; end
  class RateLimitExceeded < Error; end
  class InvalidAssetPair < Error; end

  def self.trades(pair:, since:)
    limiter = TRADE_REQUESTS.compute_if_absent(pair) { Limiter::RateQueue.new(50, interval: 60, balanced: true) }
    limiter.shift
    response = connection.get('public/Trades', pair:, since:, count: TRADE_PAGE_SIZE).body
    check_response(response)

    result = response.fetch('result')
    trades = result.fetch(pair).map { |trade_params| Trade.new(*trade_params) }

    TradesResponse.new(trades, result.fetch('last'))
  end

  def self.asset_pairs
    response = connection.get('public/AssetPairs').body
    check_response(response)

    response.fetch('result').filter_map do |name_on_exchange, pair_params|
      if pair_params['status'] == 'online'
        pair_params.slice('altname', 'quote', 'base', 'cost_decimals',
                          'lot_decimals').merge('name_on_exchange' => name_on_exchange)
      end
    end
  end

  def self.connection
    Faraday.new(url: 'https://api.kraken.com/0') do |builder|
      builder.request :json
      builder.response :json
      builder.response :raise_error
    end
  end

  def self.check_response(response)
    errors = response.fetch('error')
    raise(RateLimitExceeded, errors.join(', ')) if errors.include?('EGeneral:Too many requests')
    raise(InvalidAssetPair, errors.join(', ')) if errors.include?('EQuery:Invalid asset pair')
    raise(Error, errors.join(', ')) if errors.any?
  end

  private_class_method :connection, :check_response
end
