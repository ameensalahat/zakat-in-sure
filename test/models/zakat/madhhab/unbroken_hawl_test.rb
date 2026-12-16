require "test_helper"

# The hawl of the Shafi'i, Hanbali and Maliki schools: net wealth must stay at or above nisab
# on every day (zakat-rulings.md, nisab drops during the year, cash, gold, silver).
class Zakat::Madhhab::UnbrokenHawlTest < ActiveSupport::TestCase
  include BalanceTestHelper

  setup do
    ExchangeRate.stubs(:provider).returns(nil)
    @family = families(:empty)
    @user = users(:empty)
    @zakat_date = Date.new(2026, 6, 1)
    @start_date = @zakat_date - Zakat::Config.lunar_year_days
    @nisab = Money.new(25_500, "ILS")
    @bank = @family.accounts.create!(name: "Bank", accountable: Depository.new, currency: "ILS", balance: 0, owner: @user)
  end

  test "it breaks the year below nisab, where the Hanafi hawl would keep it" do
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    create_balance(account: @bank, date: @start_date + 100, balance: 1_000)
    create_balance(account: @bank, date: @zakat_date, balance: 30_000)

    assert_equal :below_nisab_during, hawl.reason
    assert_equal @start_date + 100, hawl.detail[:dipped_below_nisab_on]
    assert Zakat::Madhhab::Hanafi::Hawl.new(accounts: { @bank => :zakatable }, currency: "ILS", zakat_date: @zakat_date, nisab_on: ->(_date) { @nisab }).complete?
  end

  test "one day below nisab is enough, and the first such day is the one reported" do
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    create_balance(account: @bank, date: @start_date + 200, balance: 25_499)
    create_balance(account: @bank, date: @start_date + 201, balance: 30_000)
    create_balance(account: @bank, date: @start_date + 300, balance: 100)
    create_balance(account: @bank, date: @start_date + 301, balance: 30_000)

    assert_equal :below_nisab_during, hawl.reason
    assert_equal @start_date + 200, hawl.detail[:dipped_below_nisab_on]
  end

  test "a year that stays at or above nisab on every day is complete" do
    create_balance(account: @bank, date: @start_date, balance: 25_500)
    create_balance(account: @bank, date: @start_date + 100, balance: 40_000)
    create_balance(account: @bank, date: @zakat_date, balance: 26_000)

    checker = hawl
    assert checker.complete?
    assert_nil checker.detail[:dipped_below_nisab_on]
  end

  test "reaching zero is reported as zero, not as a dip" do
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    create_balance(account: @bank, date: @start_date + 100, balance: 0)
    create_balance(account: @bank, date: @start_date + 101, balance: 30_000)

    assert_equal :reached_zero, hawl.reason
  end

  test "below nisab on the first or the last day is reported as before" do
    create_balance(account: @bank, date: @start_date, balance: 20_000)
    assert_equal :below_nisab_at_start, hawl.reason

    other = @family.accounts.create!(name: "Other", accountable: Depository.new, currency: "ILS", balance: 0, owner: @user)
    create_balance(account: other, date: @start_date, balance: 30_000)
    create_balance(account: other, date: @zakat_date, balance: 20_000)
    assert_equal :below_nisab_at_end, hawl(accounts: { other => :zakatable }).reason
  end

  test "debts count against the net on every day" do
    card = @family.accounts.create!(name: "Visa", accountable: CreditCard.new, currency: "ILS", balance: 0, owner: @user)
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    create_balance(account: card, date: @start_date, balance: 0)
    create_balance(account: card, date: @start_date + 50, balance: 6_000)

    checker = hawl(accounts: { @bank => :zakatable, card => :deductible })

    assert_equal :below_nisab_during, checker.reason
    assert_equal @start_date + 50, checker.detail[:dipped_below_nisab_on]
  end

  test "a debt taken off cash only cannot take off more than the bank accounts hold that day" do
    card = @family.accounts.create!(name: "Visa", accountable: CreditCard.new, currency: "ILS", balance: 0, owner: @user)
    goods = @family.accounts.create!(name: "Goods", accountable: OtherAsset.new, currency: "ILS", balance: 0, owner: @user)
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    create_balance(account: goods, date: @start_date, balance: 40_000)
    create_balance(account: card, date: @start_date, balance: 60_000)
    accounts = { @bank => :zakatable, goods => :zakatable, card => :deductible }

    in_full = Zakat::Madhhab::UnbrokenHawl.new(accounts: accounts, currency: "ILS", zakat_date: @zakat_date, nisab_on: ->(_date) { @nisab })
    from_cash = Zakat::Madhhab::UnbrokenHawl.new(accounts: accounts, currency: "ILS", zakat_date: @zakat_date, nisab_on: ->(_date) { @nisab }, debt_from_cash: true)

    assert_equal :below_nisab_at_start, in_full.reason
    assert_equal Money.new(10_000, "ILS"), in_full.detail[:net_at_start]
    assert from_cash.complete?
    assert_equal Money.new(40_000, "ILS"), from_cash.detail[:net_at_start]
  end

  test "the nisab of each day is used, so a price that rises can break the year" do
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    rising = ->(date) { date < @start_date + 150 ? @nisab : Money.new(31_000, "ILS") }

    assert_equal :below_nisab_during, hawl(nisab_on: rising).reason
    assert_equal @start_date + 150, hawl(nisab_on: rising).detail[:dipped_below_nisab_on]
  end

  test "a day with no nisab price is missing prices, never a pass" do
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    gap = ->(date) { date == @start_date + 10 ? nil : @nisab }

    assert_equal :missing_prices, hawl(nisab_on: gap).reason
  end

  test "each day's nisab is asked for once" do
    create_balance(account: @bank, date: @start_date, balance: 30_000)
    asked = Hash.new(0)
    counting = ->(date) { asked[date] += 1; @nisab }

    hawl(nisab_on: counting).reason

    assert_equal [ 1 ], asked.values.uniq
    assert_equal Zakat::Config.lunar_year_days + 1, asked.size
  end

  private
    def hawl(accounts: { @bank => :zakatable }, nisab_on: ->(_date) { @nisab })
      Zakat::Madhhab::UnbrokenHawl.new(accounts: accounts, currency: "ILS", zakat_date: @zakat_date, nisab_on: nisab_on)
    end
end
