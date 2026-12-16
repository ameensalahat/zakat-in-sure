require "test_helper"

class Zakat::HarvestsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    @user.update!(preferences: { "preview_features_enabled" => true, "religion" => "islam" })
  end

  test "shows the empty calculator" do
    get zakat_harvest_url

    assert_response :success
    assert_select "input[name='harvest[harvest_kg]']"
    assert_select "select[name='harvest[irrigation]'] option[value=natural]"
    assert_not_includes response.body, I18n.t("zakat.harvests.show.due")
  end

  test "calculates the user's share at the rate for how the land was watered" do
    get zakat_harvest_url, params: { harvest: { harvest_kg: "2000", ownership_percent: "25", irrigation: "costly" } }

    assert_response :success
    assert_includes response.body, I18n.t("zakat.harvests.show.kg", amount: "500")
    assert_includes response.body, I18n.t("zakat.harvests.show.kg", amount: "25")
    assert_includes response.body, I18n.t("zakat.harvests.show.rates.costly")
    assert_select "input[name='harvest[harvest_kg]'][value='2000']"
  end

  test "a Hanafi harvest has no nisab and shows the Hanafi notes" do
    get zakat_harvest_url, params: { harvest: { harvest_kg: "50", ownership_percent: "100", irrigation: "natural" } }

    assert_includes response.body, I18n.t("zakat.harvests.show.kg", amount: "5")
    assert_includes response.body, I18n.t("zakat.harvests.show.no_nisab")
    assert_includes response.body, ERB::Util.html_escape(I18n.t("zakat.harvests.show.notes.hanafi").first)
  end

  test "the Shafi'i, Hanbali and Maliki owe nothing below five awsuq and show the notes of the three schools" do
    %w[shafii hanbali maliki].each do |school|
      @user.update!(preferences: @user.preferences.merge("zakat" => { "madhhab" => school }))

      get zakat_harvest_url, params: { harvest: { harvest_kg: "600", ownership_percent: "100", irrigation: "natural" } }
      assert_includes response.body, I18n.t("zakat.harvests.show.kg", amount: "0"), school
      assert_includes response.body, I18n.t("zakat.harvests.show.kg", amount: "653"), school
      assert_not_includes response.body, I18n.t("zakat.harvests.show.no_nisab"), school
      assert_includes response.body, ERB::Util.html_escape(I18n.t("zakat.harvests.show.notes.majority").first), school

      get zakat_harvest_url, params: { harvest: { harvest_kg: "2000", ownership_percent: "100", irrigation: "costly" } }
      assert_includes response.body, I18n.t("zakat.harvests.show.kg", amount: "100"), school
    end
  end

  test "invalid figures show what is wrong and no result" do
    get zakat_harvest_url, params: { harvest: { harvest_kg: "-1", ownership_percent: "25", irrigation: "natural" } }

    assert_response :success
    assert_not_includes response.body, I18n.t("zakat.harvests.show.due")
  end

  test "nothing is saved" do
    assert_no_changes -> { @user.reload.preferences } do
      get zakat_harvest_url, params: { harvest: { harvest_kg: "100", ownership_percent: "100", irrigation: "natural" } }
    end
  end

  test "is only for preview users whose religion is Islam" do
    @user.update!(preferences: { "preview_features_enabled" => true })
    get zakat_harvest_url
    assert_redirected_to settings_preferences_path
  end

  test "the zakat page links to the calculator" do
    @user.update!(preferences: @user.preferences.merge("zakat" => { "enabled" => true }))
    Zakat::Calculator.any_instance.stubs(:result).returns(Zakat::Result.new(status: :not_due, lines: []))

    get zakat_url

    assert_select "a[href=?]", zakat_harvest_path
  end
end
