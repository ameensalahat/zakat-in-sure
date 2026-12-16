module Zakat
  module Madhhab
    class Hanbali < Base
      def key = "hanbali"
      def account_rules_class = AccountRules
      # metal_intent: worn jewellery carries no zakat (the well-known view of the school).
      # Not :repayment_expected: money owed is paid on when received whether or not the debtor
      # can pay, so the answer changes nothing.
      def relevant_question_keys = %i[other_asset_kind hold_to_sell share_intent metal_intent]
      def debt_deduction = :full          # zakat-rulings.md: Debts the user owes, Hanbali: deducted
      def allows_early_payment? = true    # zakat-rulings.md: Paying zakat early
      def hawl_checker = UnbrokenHawl
      def harvest_rule = HarvestRule::FIVE_AWSUQ
    end
  end
end
