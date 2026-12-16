module Zakat
  module Madhhab
    class Shafii < Base
      def key = "shafii"
      def account_rules_class = AccountRules
      # metal_intent: worn jewellery carries no zakat. repayment_expected: a debt the debtor can
      # pay is due every year. Neither applies in the Hanafi rules.
      def relevant_question_keys = %i[other_asset_kind hold_to_sell share_intent metal_intent repayment_expected]
      def debt_deduction = :none          # zakat-rulings.md: Debts the user owes, Shafi'i: not deducted
      def allows_early_payment? = true    # zakat-rulings.md: Paying zakat early
      def hawl_checker = UnbrokenHawl
      def harvest_rule = HarvestRule::FIVE_AWSUQ
    end
  end
end
