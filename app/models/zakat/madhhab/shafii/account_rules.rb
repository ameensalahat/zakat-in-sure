module Zakat
  module Madhhab
    class Shafii
      # Shafi'i: worn jewellery carries no zakat, money owed is due every year while the debtor
      # can pay, and debts owed to people are not taken off. The rest is shared
      # (Zakat::Madhhab::AccountRules).
      class AccountRules < Zakat::Madhhab::AccountRules
        RULES = compose(
          jewellery: worn_jewellery_rules,
          owed: [
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque], repayment_expected: "yes" },
              asks: %i[other_asset_kind repayment_expected],
              lines: [ { treatment: :zakatable, amount: :balance, reason: :owed_every_year, question_key: :repayment_expected } ],
              evidence: "zakat-rulings.md, debt owed to the user (Shafi'i): zakat is due at the end of every year while the debtor can pay; IIFA 1 (1/2); IslamOnline (zakat on debts)"
            },
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque], repayment_expected: "no" },
              asks: %i[other_asset_kind repayment_expected],
              lines: [ { treatment: :exempt, amount: :balance, reason: :due_when_received, question_key: :repayment_expected } ],
              evidence: "zakat-rulings.md, debt owed to the user (Shafi'i): when the debtor cannot or will not pay, the preferred view is that it is paid when received, for past years; IslamOnline (zakat on debts)"
            },
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque] },
              asks: %i[other_asset_kind repayment_expected],
              lines: [ { treatment: :needs_answer, amount: :balance, question_key: :repayment_expected } ],
              evidence: "zakat-rulings.md, debt owed to the user (Shafi'i): depends on whether the debtor can pay; IslamOnline (zakat on debts)"
            }
          ],
          debts: [
            {
              account_type: "CreditCard",
              lines: [ { treatment: :exempt, amount: :balance, reason: :debt_not_deducted } ],
              evidence: "Dar al-Ifta Egypt 15928: the Shafi'i do not deduct debts owed to people from zakatable wealth"
            },
            {
              account_type: "OtherLiability",
              lines: [ { treatment: :exempt, amount: :balance, reason: :debt_not_deducted } ],
              evidence: "Dar al-Ifta Egypt 15928: the Shafi'i do not deduct debts owed to people from zakatable wealth"
            },
            {
              account_type: "Loan",
              lines: [ { treatment: :exempt, amount: :balance, reason: :debt_not_deducted } ],
              evidence: "Dar al-Ifta Egypt 15928: the Shafi'i do not deduct debts owed to people from zakatable wealth"
            }
          ]
        )
      end
    end
  end
end
