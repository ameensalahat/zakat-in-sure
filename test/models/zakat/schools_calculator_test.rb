require "test_helper"

# The same balances give each school its own answer (zakat-rulings.md, madhhab-dependent rules),
# through the real calculator and the real rule sets.
class Zakat::SchoolsCalculatorTest < ActiveSupport::TestCase
  include BalanceTestHelper

  setup do
    ExchangeRate.stubs(:provider).returns(nil)
    @family = families(:empty)
    @family.update!(currency: "ILS")
    @user = users(:empty)
    @today = Date.new(2025, 12, 1)
    @due = Date.new(2025, 6, 1)
    # Nisab 10,000 for 85 g of gold.
    ExchangeRate.insert_all((Date.new(2023, 1, 1)..@today).map do |date|
      { from_currency: "XAU", to_currency: "ILS", rate: BigDecimal("3659.2353"), date: date }
    end)
    @bank = @family.accounts.create!(name: "Bank", accountable: Depository.new(subtype: "checking"), currency: "ILS", balance: 0, owner: @user)
    create_balance(account: @bank, date: Date.new(2023, 1, 1), balance: 20_000)
  end

  test "a dip below nisab in the year breaks it for the Shafi'i, Hanbali and Maliki, not for the Hanafi" do
    create_balance(account: @bank, date: @due - 100, balance: 1_000)
    create_balance(account: @bank, date: @due - 99, balance: 20_000)

    hanafi = result_for("hanafi")
    assert_equal [ :due, Money.new(500, "ILS") ], [ hanafi.status, hanafi.zakat_due ]

    %w[shafii hanbali maliki].each do |school|
      result = result_for(school)

      assert_equal [ :not_due, :below_nisab_during ], [ result.status, result.reason ], school
      assert_equal @due - 100, result.hawl_detail[:dipped_below_nisab_on], school
    end
  end

  test "money that stays above nisab all year is due in all four schools" do
    %w[hanafi shafii hanbali maliki].each do |school|
      result = result_for(school)

      assert_equal [ :due, Money.new(500, "ILS") ], [ result.status, result.zakat_due ], school
    end
  end

  test "a debt comes off in the Hanafi and Hanbali schools, not in the Shafi'i" do
    visa = @family.accounts.create!(name: "Visa", accountable: CreditCard.new, currency: "ILS", balance: 0, owner: @user)
    create_balance(account: visa, date: Date.new(2023, 1, 1), balance: 4_000)

    assert_equal Money.new(400, "ILS"), result_for("hanafi").zakat_due
    assert_equal Money.new(400, "ILS"), result_for("hanbali").zakat_due
    assert_equal Money.new(500, "ILS"), result_for("shafii").zakat_due
  end

  test "a Maliki debt comes off cash unless goods the user owns could pay it, and waits for that answer" do
    visa = @family.accounts.create!(name: "Visa", accountable: CreditCard.new, currency: "ILS", balance: 0, owner: @user)
    create_balance(account: visa, date: Date.new(2023, 1, 1), balance: 4_000)

    waiting = result_for("maliki")
    assert_equal Money.new(500, "ILS"), waiting.zakat_due
    assert_equal [ :debt_coverable ], waiting.pending_questions.map(&:key)

    Zakat::Settings.new(@user).answer!(:debt_coverable, account: visa, value: "no")
    assert_equal Money.new(400, "ILS"), result_for("maliki").zakat_due

    Zakat::Settings.new(@user.reload).answer!(:debt_coverable, account: visa, value: "yes")
    assert_equal Money.new(500, "ILS"), result_for("maliki").zakat_due
  end

  test "a Maliki debt cannot take off more than the cash there is" do
    visa = @family.accounts.create!(name: "Visa", accountable: CreditCard.new, currency: "ILS", balance: 0, owner: @user)
    create_balance(account: visa, date: Date.new(2023, 1, 1), balance: 25_000)
    Zakat::Settings.new(@user).answer!(:debt_coverable, account: visa, value: "no")

    result = result_for("maliki")

    assert_equal Money.new(20_000, "ILS"), result.deductible_total
    assert_equal Money.new(0, "ILS"), result.net
    assert_equal :not_due, result.status
  end

  test "only the Maliki refuse early payment" do
    {
      "hanafi" => true, "shafii" => true, "hanbali" => true, "maliki" => false
    }.each do |school, allowed|
      result = Zakat::Calculator.new(user: configured(school, zakat_date: @today + 60), family: @family, today: @today).result

      assert result.estimate, school
      assert_equal allowed, result.early_payment, school
    end
  end

  private
    def configured(school, zakat_date: @due)
      Zakat::Settings.new(@user).update!(enabled: true, madhhab: school, nisab_basis: "gold_85g", zakat_date: zakat_date)
      @user.reload
    end

    def result_for(school)
      Zakat::Calculator.new(user: configured(school), family: @family, today: @today, upcoming: false).result
    end
end
