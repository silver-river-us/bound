require_relative "rates"
require_relative "receipts"

module Shipping
  def self.label(weight)
    Receipts.issue(Rates.quote(weight))
  end
end

puts Shipping.label(2) if __FILE__ == $PROGRAM_NAME
