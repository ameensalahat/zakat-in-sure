module Zakat
  module Madhhab
    class Maliki < Base
      def key = "maliki"
      def account_rules_class = AccountRules
      # metal_intent: worn jewellery carries no zakat. debt_kind and repayment_expected: what a
      # debt owed to the user is and whether it will be paid. debt_coverable: whether goods the
      # user owns could pay a debt the user owes.
      def relevant_question_keys = %i[other_asset_kind hold_to_sell share_intent metal_intent debt_kind repayment_expected debt_coverable]
      def debt_deduction = :from_cash     # zakat-rulings.md: Debts the user owes, Maliki
      def allows_early_payment? = false   # zakat-rulings.md: Paying zakat early, Maliki: not allowed
      def hawl_checker = UnbrokenHawl
      def harvest_rule = HarvestRule::FIVE_AWSUQ
    end
  end
end
