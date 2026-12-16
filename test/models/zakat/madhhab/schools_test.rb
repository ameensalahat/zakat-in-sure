require "test_helper"

# One row of the madhhab table in docs/zakat/zakat-rulings.md per test. The rules the four schools
# share (interest, bonds, insurance, crypto, pensions) are checked once, as "the same in all four".
class Zakat::Madhhab::SchoolsTest < ActiveSupport::TestCase
  SCHOOLS = %w[hanafi shafii hanbali maliki].freeze

  class ValuationStub
    attr_reader :as_of

    def initialize(as_of:) = (@as_of = as_of; @values = {})

    def set(account, balance:, cash_balance: 0) = @values[account.id] = { balance: balance, cash_balance: cash_balance }
    def balance(account) = Money.new(@values.fetch(account.id)[:balance], account.currency)
    def cash_balance(account) = Money.new(@values.fetch(account.id)[:cash_balance], account.currency)
    def holdings(_account) = []
    def existed?(account) = @values.key?(account.id)
  end

  setup do
    @user = users(:family_admin)
    @user.update!(preferences: {})
    @settings = Zakat::Settings.new(@user)
    @valuation = ValuationStub.new(as_of: Date.current)
  end

  test "every school is in the registry and builds its own rule set" do
    assert_equal SCHOOLS, Zakat::Madhhab.available
    SCHOOLS.each { |school| assert_equal school, Zakat::Madhhab.for(school).key }
  end

  test "interest and joint ownership have one answer in all four schools" do
    SCHOOLS.each do |school|
      rule_set = Zakat::Madhhab.for(school)

      assert_equal :exclude_and_purify, rule_set.interest_policy, school
      assert_equal :each_owner_own_share, rule_set.joint_ownership_policy, school
    end
  end

  test "policies per school follow the madhhab table" do
    expected = {
      "hanafi" => { debts: :full, early: true, breaks: false, hawl: Zakat::Madhhab::Hanafi::Hawl },
      "shafii" => { debts: :none, early: true, breaks: true, hawl: Zakat::Madhhab::UnbrokenHawl },
      "hanbali" => { debts: :full, early: true, breaks: true, hawl: Zakat::Madhhab::UnbrokenHawl },
      "maliki" => { debts: :from_cash, early: false, breaks: true, hawl: Zakat::Madhhab::UnbrokenHawl }
    }

    expected.each do |school, policy|
      rule_set = Zakat::Madhhab.for(school)

      assert_equal policy[:debts], rule_set.debt_deduction, school
      assert_equal policy[:debts] != :none, rule_set.deduct_debts?, school
      assert_equal policy[:early], rule_set.allows_early_payment?, school
      assert_equal policy[:breaks], rule_set.hawl_breaks_below_nisab?, school
      assert_equal policy[:hawl], rule_set.hawl_checker, school
    end
  end

  test "every rule has evidence, every needs_answer line a question, and the last rule matches anything" do
    SCHOOLS.each do |school|
      rules = Zakat::Madhhab.for(school).account_rules_class::RULES

      rules.each do |rule|
        assert rule[:evidence].present?, "#{school}: #{rule.inspect}"
        rule[:lines].select { |line| line[:treatment] == :needs_answer }.each do |line|
          assert line[:question_key].present?, "#{school}: #{rule.inspect}"
        end
      end
      assert_equal [ :lines, :evidence ], rules.last.keys, school
    end
  end

  test "a school asks about every question its rules depend on, except where the answer changes nothing" do
    skipped = { "hanafi" => %i[metal_intent repayment_expected], "hanbali" => %i[repayment_expected] }

    SCHOOLS.each do |school|
      rule_set = Zakat::Madhhab.for(school)
      asked = rule_set.account_rules_class::RULES.flat_map { |rule| Array(rule[:asks]) }.uniq & Zakat::Questions::OPTIONS.keys
      missing = asked - rule_set.relevant_question_keys - skipped.fetch(school, [])

      assert_empty missing, "#{school} never asks #{missing.inspect}"
    end
  end

  test "every source a rule cites has an entry in sources.yml" do
    SCHOOLS.each do |school|
      Zakat::Madhhab.for(school).account_rules_class::RULES.each do |rule|
        assert Zakat::Sources.cited_in(rule[:evidence]).any?, "#{school}: #{rule[:evidence]}" unless rule[:evidence].start_with?("Hard rule", "Items not calculated", "Account types")
      end
    end
  end

  test "deposits, bonds, insurance, pensions, crypto and property are the same in all four schools" do
    accounts = [
      create_account(Depository, subtype: "checking", balance: 900),
      create_account(Depository, subtype: "cash", balance: 100),
      create_account(Investment, subtype: "gold", balance: 700),
      create_account(Investment, subtype: "pension", balance: 800),
      create_account(Investment, subtype: "life_insurance", balance: 300),
      create_account(Crypto, balance: 4000, cash_balance: 500),
      create_account(Property, balance: 400_000),
      create_account(Vehicle, balance: 20_000)
    ]
    answer(:hold_to_sell, accounts[-2], "no")
    answer(:hold_to_sell, accounts[-1], "yes")

    by_school = SCHOOLS.to_h do |school|
      [ school, accounts.map { |account| classify(school, account).map { |line| [ line.treatment, line.amount, line.reason ] } } ]
    end

    SCHOOLS.drop(1).each { |school| assert_equal by_school["hanafi"], by_school[school], school }
  end

  # ---- worn jewellery: Hanafi zakatable; Shafi'i, Hanbali, Maliki no zakat when worn ----

  test "gold and silver jewellery: the Hanafi count it whatever it is for" do
    account = create_account(OtherAsset, subtype: "gold_silver", balance: 8000)

    [ nil, "wear", "save", "sell" ].each do |intent|
      answer(:metal_intent, account, intent)
      line = classify("hanafi", account).sole

      assert_equal [ :zakatable, Money.new(8000, "USD") ], [ line.treatment, line.amount ], intent.inspect
    end
  end

  test "gold and silver jewellery: the other three schools exempt what is worn and count what is saved or for sale" do
    %w[shafii hanbali maliki].each do |school|
      account = create_account(OtherAsset, subtype: "gold_silver", balance: 8000)

      line = classify(school, account).sole
      assert_equal [ :needs_answer, :metal_intent ], [ line.treatment, line.question_key ], "#{school} unanswered"

      answer(:metal_intent, account, "wear")
      line = classify(school, account).sole
      assert_equal [ :exempt, :worn_jewellery, Money.new(8000, "USD") ], [ line.treatment, line.reason, line.amount ], "#{school} worn"

      %w[save sell].each do |intent|
        answer(:metal_intent, account, intent)
        line = classify(school, account).sole
        assert_equal [ :zakatable, :saved_gold ], [ line.treatment, line.reason ], "#{school} #{intent}"
      end
    end
  end

  test "worn jewellery in the Hanbali school names the narration that makes it due" do
    account = create_account(OtherAsset, subtype: "gold_silver", balance: 8000)
    answer(:metal_intent, account, "wear")

    assert_match "Ibn Baz", classify("hanbali", account).sole.evidence
    assert_no_match(/narration/, classify("shafii", account).sole.evidence)
  end

  # ---- money owed to the user ----

  test "money owed: the Hanafi pay on it when it is received, whatever the answer" do
    account = create_account(OtherAsset, subtype: "receivable", balance: 2000)

    [ nil, "yes", "no" ].each do |repayment|
      answer(:repayment_expected, account, repayment)
      line = classify("hanafi", account).sole

      assert_equal [ :exempt, :due_when_received ], [ line.treatment, line.reason ], repayment.inspect
    end
  end

  test "money owed: the Shafi'i count it every year while the debtor can pay" do
    %w[receivable cheque].each do |kind|
      account = create_account(OtherAsset, subtype: kind, balance: 2000)

      assert_equal [ :needs_answer, :repayment_expected ], classify("shafii", account).sole.then { |line| [ line.treatment, line.question_key ] }

      answer(:repayment_expected, account, "yes")
      assert_equal [ :zakatable, :owed_every_year ], classify("shafii", account).sole.then { |line| [ line.treatment, line.reason ] }

      answer(:repayment_expected, account, "no")
      assert_equal [ :exempt, :due_when_received ], classify("shafii", account).sole.then { |line| [ line.treatment, line.reason ] }
    end
  end

  test "money owed: the Hanbali pay on it when it is received, and the page says the school is divided" do
    account = create_account(OtherAsset, subtype: "receivable", balance: 2000)

    [ nil, "yes", "no" ].each do |repayment|
      answer(:repayment_expected, account, repayment)
      line = classify("hanbali", account).sole

      assert_equal [ :exempt, :due_when_received_hanbali ], [ line.treatment, line.reason ], repayment.inspect
    end
    assert_equal [ [ :other_asset_kind, nil ] ], rules("hanbali").questions(account)
  end

  test "money owed: the Maliki tell a sale debt from a loan" do
    account = create_account(OtherAsset, subtype: "receivable", balance: 2000)

    line = classify("maliki", account).sole
    assert_equal [ :needs_answer, :debt_kind ], [ line.treatment, line.question_key ]
    assert_equal [ [ :other_asset_kind, nil ], [ :debt_kind, nil ] ], rules("maliki").questions(account)

    answer(:debt_kind, account, "loan")
    line = classify("maliki", account).sole
    assert_equal [ :exempt, :due_once_when_received ], [ line.treatment, line.reason ]

    answer(:debt_kind, account, "trade")
    line = classify("maliki", account).sole
    assert_equal [ :needs_answer, :repayment_expected ], [ line.treatment, line.question_key ]
    assert_equal [ [ :other_asset_kind, nil ], [ :debt_kind, nil ], [ :repayment_expected, nil ] ], rules("maliki").questions(account)

    answer(:repayment_expected, account, "yes")
    assert_equal [ :zakatable, :owed_every_year ], classify("maliki", account).sole.then { |l| [ l.treatment, l.reason ] }

    answer(:repayment_expected, account, "no")
    assert_equal [ :exempt, :due_once_when_received ], classify("maliki", account).sole.then { |l| [ l.treatment, l.reason ] }
  end

  # ---- debts the user owes ----

  test "debts: the Hanafi and the Hanbali take cards and liabilities off, and a loan waits for an answer" do
    %w[hanafi hanbali].each do |school|
      [ CreditCard, OtherLiability ].each do |type|
        line = classify(school, create_account(type, balance: 3000)).sole

        assert_equal [ :deductible, Money.new(3000, "USD") ], [ line.treatment, line.amount ], "#{school} #{type}"
      end
      loan = classify(school, create_account(Loan, balance: 100_000)).sole
      assert_equal [ :needs_answer, :loan_deduction ], [ loan.treatment, loan.question_key ], school
    end
  end

  test "debts: the Shafi'i take no debt off" do
    [ CreditCard, OtherLiability, Loan ].each do |type|
      line = classify("shafii", create_account(type, balance: 3000)).sole

      assert_equal [ :exempt, :debt_not_deducted, Money.new(3000, "USD") ], [ line.treatment, line.reason, line.amount ], type.name
    end
  end

  test "debts: the Maliki ask whether goods the user owns could pay the debt" do
    card = create_account(CreditCard, balance: 3000)

    line = classify("maliki", card).sole
    assert_equal [ :needs_answer, :debt_coverable ], [ line.treatment, line.question_key ]
    assert_equal [ [ :debt_coverable, nil ] ], rules("maliki").questions(card)

    answer(:debt_coverable, card, "no")
    assert_equal [ :deductible, Money.new(3000, "USD") ], classify("maliki", card).sole.then { |l| [ l.treatment, l.amount ] }

    answer(:debt_coverable, card, "yes")
    assert_equal [ :exempt, :debt_covered_by_goods ], classify("maliki", card).sole.then { |l| [ l.treatment, l.reason ] }

    loan = create_account(Loan, balance: 100_000)
    assert_equal [ :needs_answer, :loan_deduction ], classify("maliki", loan).sole.then { |l| [ l.treatment, l.question_key ] }
  end

  # ---- harvest ----

  test "harvest: the Hanafi have no nisab, the other three need five awsuq" do
    assert_nil Zakat::Madhhab.for("hanafi").harvest_rule.nisab_kg

    %w[shafii hanbali maliki].each do |school|
      rule = Zakat::Madhhab.for(school).harvest_rule

      assert_equal BigDecimal("653"), rule.nisab_kg, school
      assert_equal [ BigDecimal("0.10"), BigDecimal("0.05") ], [ rule.rate_for("natural"), rule.rate_for("costly") ], school
      assert_equal :majority, rule.notes_key, school
      assert_equal [ "Bukhari 1483", "Bukhari 1447" ], Zakat::Sources.cited_in(rule.evidence).map(&:title).map { |title| title[/Bukhari \d+/] }, school
    end
  end

  private
    def rules(school) = Zakat::Madhhab.for(school).account_rules_class.new(@settings, valuation: @valuation)
    def classify(school, account) = Zakat::Madhhab.for(school).classify(account, settings: @settings, valuation: @valuation)
    def answer(key, account, value) = @settings.answer!(key, account: account, value: value)

    def create_account(type, balance:, subtype: nil, cash_balance: nil)
      accountable = type.new
      accountable.subtype = subtype if subtype
      attrs = { family: @user.family, owner: @user, name: "#{type.name} #{SecureRandom.hex(3)}", balance: balance, currency: "USD", accountable: accountable }
      attrs[:cash_balance] = cash_balance if cash_balance
      account = Account.create!(attrs)
      @valuation.set(account, balance: balance, cash_balance: cash_balance || 0)
      account
    end
end
