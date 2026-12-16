require "test_helper"

# The nisab is checked against what is counted, not against whole account balances.
class Zakat::CalculatorNisabTest < ActiveSupport::TestCase
  include BalanceTestHelper

  setup do
    ExchangeRate.stubs(:provider).returns(nil)
    @family = families(:empty)
    @family.update!(currency: "ILS")
    @user = users(:empty)
    @today = Date.new(2025, 12, 1)
    # Nisab 10,000 for 85 g of gold.
    ExchangeRate.insert_all((Date.new(2023, 1, 1)..@today).map do |date|
      { from_currency: "XAU", to_currency: "ILS", rate: BigDecimal("3659.2353"), date: date }
    end)
    Zakat::Settings.new(@user).update!(enabled: true, madhhab: "hanafi", nisab_basis: "gold_85g", zakat_date: Date.new(2025, 6, 1))
    @user.reload
  end

  test "holdings that still wait for an answer do not carry the cash over the nisab" do
    account!("Broker", Investment.new, balance: 51_000, cash_balance: 1_000)

    result = calculate

    assert_equal [ :not_due, :awaiting_answers ], [ result.status, result.reason ]
    assert_nil result.zakat_due
    assert_equal Money.new(1_000, "ILS"), result.hawl_detail[:net_at_end]
  end

  test "an account that waits whole can also be what the answer depends on" do
    account!("Cash", Depository.new(subtype: "cash"), balance: 1_000)
    account!("Land", Property.new, balance: 50_000)

    assert_equal [ :not_due, :awaiting_answers ], calculate.then { |r| [ r.status, r.reason ] }
  end

  test "it is simply below nisab when the waiting amounts could not change that" do
    account!("Broker", Investment.new, balance: 3_000, cash_balance: 1_000)

    assert_equal [ :not_due, :below_nisab_at_start ], calculate.then { |r| [ r.status, r.reason ] }
  end

  test "counted money above the nisab is due while other amounts wait" do
    account!("Broker", Investment.new, balance: 70_000, cash_balance: 20_000)

    result = calculate

    assert_equal [ :due, Money.new(500, "ILS") ], [ result.status, result.zakat_due ]
    assert_equal Money.new(20_000, "ILS"), result.hawl_detail[:net_at_end]
  end

  private
    def account!(name, accountable, balance:, cash_balance: balance)
      account = @family.accounts.create!(name: name, accountable: accountable, currency: "ILS", balance: balance, owner: @user)
      create_balance(account: account, date: Date.new(2023, 1, 1), balance: balance, cash_balance: cash_balance)
      account
    end

    def calculate
      Zakat::Calculator.new(user: @user, family: @family, today: @today, upcoming: false).result
    end
end
