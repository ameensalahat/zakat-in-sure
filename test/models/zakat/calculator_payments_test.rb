require "test_helper"

# A payment belongs to one zakat year: the one it was recorded for, or else the one its date falls in.
class Zakat::CalculatorPaymentsTest < ActiveSupport::TestCase
  include BalanceTestHelper

  setup do
    ExchangeRate.stubs(:provider).returns(nil)
    @family = families(:empty)
    @family.update!(currency: "ILS")
    @user = users(:empty)
    @anchor = Date.new(2024, 6, 1)
    @due = @anchor + Zakat::Config.lunar_year_days
    @today = @due + 40
    # Nisab 10,000 for 85 g of gold.
    ExchangeRate.insert_all((Date.new(2023, 1, 1)..@today).map do |date|
      { from_currency: "XAU", to_currency: "ILS", rate: BigDecimal("3659.2353"), date: date }
    end)
    @bank = @family.accounts.create!(name: "Bank", accountable: Depository.new(subtype: "checking"), currency: "ILS", balance: 20_000, owner: @user)
    create_balance(account: @bank, date: Date.new(2023, 1, 1), balance: 20_000)
    Zakat::Settings.new(@user).update!(enabled: true, madhhab: "hanafi", nisab_basis: "gold_85g", zakat_date: @anchor)
    @user.reload
  end

  test "zakat paid after the due date counts for the year it was recorded for, and not for the next" do
    pay(500, on: @due + 10, for_year: @due)

    result = calculate

    assert_equal [ money(500), money(500), money(0) ], [ result.zakat_due, result.already_paid, result.remaining ]
    assert_equal money(0), result.add_back
    assert_equal money(0), result.upcoming.already_paid
    assert_equal money(0), result.upcoming.add_back
  end

  test "a payment on the due date counts once" do
    pay(200, on: @due)

    result = calculate

    assert_equal [ money(200), money(200) ], [ result.already_paid, result.add_back ]
    assert_equal money(0), result.upcoming.already_paid
  end

  test "zakat paid early in the year is added back to that year's wealth" do
    pay(200, on: @due - 30)

    result = calculate

    assert_equal [ money(20_200), money(200), money(200) ], [ result.net, result.add_back, result.already_paid ]
  end

  test "a late payment for the previous year does not reduce this year" do
    pay(500, on: @anchor + 60, for_year: @anchor)

    result = calculate

    assert_equal [ money(0), money(0), money(500) ], [ result.already_paid, result.add_back, result.remaining ]
  end

  private
    def pay(amount, on:, for_year: nil)
      Zakat::Payments.new(user: @user, family: @family).record!(account: @bank, amount: amount, date: on, zakat_date: for_year)
    end

    def calculate
      Zakat::Calculator.new(user: @user, family: @family, today: @today).result
    end

    def money(amount) = Money.new(amount, "ILS")
end
