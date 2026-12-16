module Zakat
  # One row of the zakat breakdown.
  # treatment: :zakatable | :exempt | :deductible | :needs_answer | :purify
  # amount: Money in the account's (or holding's) own currency, 100% of the
  #   item, or nil. The engine converts it and applies the ownership share.
  # security: the Security for a holding-level line, otherwise nil.
  # part: which part of the account the line is (:cash, :precious_metal_holdings, ...) or nil.
  Line = Data.define(:account, :security, :label, :treatment, :amount, :reason, :question_key, :evidence, :part) do
    def initialize(security: nil, part: nil, **attrs)
      super
    end
  end
end
