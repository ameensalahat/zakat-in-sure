module Zakat
  module Madhhab
    class Hanbali
      # Hanbali: worn jewellery carries no zakat (the well-known view), money owed is paid on when
      # received, and debts owed to people come off the zakatable wealth. The rest is shared
      # (Zakat::Madhhab::AccountRules).
      class AccountRules < Zakat::Madhhab::AccountRules
        RULES = compose(
          jewellery: worn_jewellery_rules(school_note: "; a narration from Ahmad, which Ibn Baz prefers, makes it due"),
          owed: [
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque] }, asks: %i[other_asset_kind],
              lines: [ { treatment: :exempt, amount: :balance, reason: :due_when_received_hanbali } ],
              evidence: "zakat-rulings.md, debt owed to the user (Hanbali): due every year but paid only when received, for all past years; if the debtor cannot pay there are two narrations from Ahmad; IIFA 1 (1/2); IslamOnline (zakat on debts)"
            }
          ],
          debts: [
            {
              account_type: "CreditCard",
              lines: [ { treatment: :deductible, amount: :balance } ],
              evidence: "Dar al-Ifta Egypt 15928; IIFA 108 (2/12): the Hanbali pay the debt first and pay zakat on what remains"
            },
            {
              account_type: "OtherLiability",
              lines: [ { treatment: :deductible, amount: :balance } ],
              evidence: "Dar al-Ifta Egypt 15928: the Hanbali pay the debt first and pay zakat on what remains"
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
