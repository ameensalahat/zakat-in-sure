module Zakat
  module Madhhab
    class Hanafi
      # Hanafi: worn jewellery is zakatable, money owed is paid on when received, and debts
      # owed to people come off the zakatable wealth. The rest is shared (Zakat::Madhhab::AccountRules).
      class AccountRules < Zakat::Madhhab::AccountRules
        RULES = compose(
          jewellery: [
            # Other Asset: the kind comes from Settings#other_asset_kind (account subtype, then the answer).
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[gold_silver gold silver] }, asks: %i[other_asset_kind metal_intent],
              lines: [ { treatment: :zakatable, amount: :balance, question_key: :metal_intent } ],
              evidence: "IslamQA 221758: Hanafi count all gold and silver, worn, saved or for sale"
            }
          ],
          owed: [
            # Hanafi: zakat on money owed to you is paid once it is received, for
            # every past year, whether or not the debtor can pay now. The
            # repayment answer is still asked and stored for other madhhabs.
            {
              account_type: "OtherAsset", answers: { other_asset_kind: %w[receivable cheque] },
              asks: %i[other_asset_kind repayment_expected],
              lines: [ { treatment: :exempt, amount: :balance, reason: :due_when_received, question_key: :repayment_expected } ],
              evidence: "zakat-rulings.md, debt owed to the user (Hanafi): paid when received, for all past years; IIFA 1 (1/2); IslamOnline (zakat on debts)"
            }
          ],
          debts: [
            {
              account_type: "CreditCard",
              lines: [ { treatment: :deductible, amount: :balance } ],
              evidence: "Dar al-Ifta Egypt 15928; IIFA 108 (2/12): the Hanafi deduct debts owed to people from zakatable wealth"
            },
            {
              account_type: "OtherLiability",
              lines: [ { treatment: :deductible, amount: :balance } ],
              evidence: "Dar al-Ifta Egypt 15928: the Hanafi deduct debts owed to people from zakatable wealth"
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
