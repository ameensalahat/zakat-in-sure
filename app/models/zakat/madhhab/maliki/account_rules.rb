module Zakat
  module Madhhab
    class Maliki
      # Maliki: worn jewellery carries no zakat; money owed from a sale is due every year while the
      # debtor can pay, a loan only once when received; a debt the user owes comes off cash unless
      # other goods could pay it. The rest is shared (Zakat::Madhhab::AccountRules).
      class AccountRules < Zakat::Madhhab::AccountRules
        DEBT_EVIDENCE = "Dar al-Ifta Egypt 15928: the Maliki take a debt off cash unless other goods the user owns can cover it".freeze

        RULES = compose(
          jewellery: worn_jewellery_rules,
          owed: [
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque], debt_kind: "loan" },
              asks: %i[other_asset_kind debt_kind],
              lines: [ { treatment: :exempt, amount: :balance, reason: :due_once_when_received, question_key: :debt_kind } ],
              evidence: "zakat-rulings.md, debt owed to the user (Maliki): a loan is zakatable once, for one year, when it is received; IslamOnline (zakat on debts)"
            },
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque], debt_kind: "trade", repayment_expected: "yes" },
              asks: %i[other_asset_kind debt_kind repayment_expected],
              lines: [ { treatment: :zakatable, amount: :balance, reason: :owed_every_year, question_key: :repayment_expected } ],
              evidence: "zakat-rulings.md, debt owed to the user (Maliki): money owed from a sale is zakatable every year while the debtor can pay; IslamOnline (zakat on debts)"
            },
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque], debt_kind: "trade", repayment_expected: "no" },
              asks: %i[other_asset_kind debt_kind repayment_expected],
              lines: [ { treatment: :exempt, amount: :balance, reason: :due_once_when_received, question_key: :repayment_expected } ],
              evidence: "zakat-rulings.md, debt owed to the user (Maliki): when the debtor cannot or will not pay, one year is due when it is received; IslamOnline (zakat on debts)"
            },
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque], debt_kind: "trade" },
              asks: %i[other_asset_kind debt_kind repayment_expected],
              lines: [ { treatment: :needs_answer, amount: :balance, question_key: :repayment_expected } ],
              evidence: "zakat-rulings.md, debt owed to the user (Maliki): depends on whether the debtor can pay; IslamOnline (zakat on debts)"
            },
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque] }, asks: %i[other_asset_kind debt_kind],
              lines: [ { treatment: :needs_answer, amount: :balance, question_key: :debt_kind } ],
              evidence: "zakat-rulings.md, debt owed to the user (Maliki): depends on whether it comes from a sale or a loan; IslamOnline (zakat on debts)"
            }
          ],
          debts: [
            {
              account_type: %w[CreditCard OtherLiability], answers: { debt_coverable: "yes" }, asks: %i[debt_coverable],
              lines: [ { treatment: :exempt, amount: :balance, reason: :debt_covered_by_goods, question_key: :debt_coverable } ],
              evidence: DEBT_EVIDENCE
            },
            {
              account_type: %w[CreditCard OtherLiability], answers: { debt_coverable: "no" }, asks: %i[debt_coverable],
              lines: [ { treatment: :deductible, amount: :balance, question_key: :debt_coverable } ],
              evidence: DEBT_EVIDENCE
            },
            {
              account_type: %w[CreditCard OtherLiability], asks: %i[debt_coverable],
              lines: [ { treatment: :needs_answer, amount: :balance, question_key: :debt_coverable } ],
              evidence: DEBT_EVIDENCE
            },
            {
              account_type: "Loan",
              lines: [ { treatment: :needs_answer, question_key: :loan_deduction } ],
              evidence: "Items not calculated: loan deduction rule open"
            }
          ]
        )
      end
    end
  end
end
