# frozen_string_literal: true

class Backtest
  RoundTrip = Data.define(:purchase, :sale) do
    def entry_cost = purchase.settled_value + purchase.fee
    def exit_proceeds = sale.settled_value
    def profit = exit_proceeds - entry_cost
  end
end
