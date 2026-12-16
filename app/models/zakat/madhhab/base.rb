module Zakat
  module Madhhab
    # Every madhhab rule set implements these. The account rules, the hawl check and the
    # harvest rule are the parts a school can change; interest and joint ownership have one
    # answer for all four schools in zakat-rulings.md, so they default here.
    class Base
      def key = raise(NotImplementedError)
      # -> a subclass of Zakat::Madhhab::AccountRules holding this school's RULES
      def account_rules_class = raise(NotImplementedError)

      # valuation: the account values on the zakat date (Zakat::Valuation)
      def classify(account, settings:, valuation:) = account_rules_class.new(settings, valuation: valuation).classify(account) # -> Array<Zakat::Line>

      # The questions the user can answer for this account, as
      # [[question_key, security_or_nil], ...]
      def questions(account, settings:, valuation:) = account_rules_class.new(settings, valuation: valuation).questions(account)

      # The question keys whose answer can change this madhhab's result;
      # the review asks only these. -> Array<Symbol>
      def relevant_question_keys = raise(NotImplementedError)

      # How debts the user owes come off zakatable wealth:
      #   :full       every debt is taken off
      #   :none       no debt is taken off
      #   :from_cash  taken off cash, gold and silver only, and only a debt that other goods
      #               the user owns could not cover (Maliki)
      def debt_deduction = raise(NotImplementedError)
      def deduct_debts? = debt_deduction != :none
      def allows_early_payment? = raise(NotImplementedError)

      # -> a Zakat::Madhhab::Hawl subclass: .new(accounts:, currency:, zakat_date:, nisab_on:)
      def hawl_checker = raise(NotImplementedError)
      # true: net wealth below nisab on any day ends the hawl; false: only the start and the
      # end of the year count.
      def hawl_breaks_below_nisab? = hawl_checker.breaks_below_nisab?

      # Interest is not owned: it leaves the zakat base and is given away in full
      # (IIFA 10 (10/2)); the ruling is the same in the four schools.
      def interest_policy = :exclude_and_purify
      # Each co-owner pays on their own share once it reaches nisab with their other wealth;
      # shares are not pooled.
      def joint_ownership_policy = :each_owner_own_share

      # Zakat on a harvest (Zakat::Harvest) -> Zakat::Madhhab::HarvestRule
      def harvest_rule = raise(NotImplementedError)
    end
  end
end
