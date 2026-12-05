require "test_helper"

class Zakat::AssessmentIntentTest < ActiveSupport::TestCase
  setup do
    @other = accounts(:other_asset)
    @property = accounts(:property)
    @vehicle = accounts(:vehicle)
    @checking = accounts(:depository)
  end

  test "other assets are left for review until an intent is chosen" do
    assert_equal :review, treatment(@other, "hanafi")
  end

  test "personal use is exempt and goods for sale or investments are zakatable" do
    Zakat::Assessment::MADHABS.each do |madhab|
      assert_equal :exempt, treatment(@other, madhab, "personal"), madhab
      assert_equal :zakatable, treatment(@other, madhab, "for_sale"), madhab
      assert_equal :zakatable, treatment(@other, madhab, "investment"), madhab
    end
  end

  test "jewellery that is worn is zakatable for Hanafis only" do
    assert_equal :zakatable, treatment(@other, "hanafi", "jewelry_worn")
    %w[maliki shafii hanbali].each do |madhab|
      assert_equal :exempt, treatment(@other, madhab, "jewelry_worn"), madhab
    end
  end

  test "jewellery kept as savings is zakatable for every school" do
    Zakat::Assessment::MADHABS.each do |madhab|
      assert_equal :zakatable, treatment(@other, madhab, "jewelry_saved"), madhab
    end
  end

  test "property and vehicles count as personal use unless held for sale or investment" do
    assert_equal :exempt, treatment(@property, "shafii")
    assert_equal :exempt, treatment(@vehicle, "shafii")
    assert_equal :zakatable, treatment(@property, "shafii", "for_sale")
    assert_equal :zakatable, treatment(@vehicle, "shafii", "investment")
  end

  test "jewellery intents do not apply to property or vehicles" do
    assert_equal :exempt, treatment(@vehicle, "hanafi", "jewelry_saved")
    assert_equal Zakat::Assessment::INTENTS - Zakat::Assessment::OTHER_ASSET_INTENTS, assessment("hanafi").intents_for(@vehicle)
  end

  test "unknown intents are ignored" do
    assert_equal :review, treatment(@other, "hanafi", "gift")
  end

  test "an asset held for sale adds its value to zakatable wealth" do
    without = assessment("shafii")
    with_sale = assessment("shafii", @property.id => "for_sale")

    assert_equal without.zakatable_total.amount + @property.balance, with_sale.zakatable_total.amount
  end

  test "lists the accounts an intent can be chosen for" do
    assert_equal [ @other, @property, @vehicle ], assessment("hanafi").intent_accounts
  end

  private
    def assessment(madhab, intents = {})
      Zakat::Assessment.new(
        accounts: [ @other, @property, @vehicle, @checking ], currency: "USD", madhab: madhab,
        nisab_basis: "gold", metal_prices: { "gold" => 40, "silver" => 1 }, intents: intents
      )
    end

    def treatment(account, madhab, intent = nil)
      intents = intent ? { account.id => intent } : {}
      assessment(madhab, intents).rows.find { |row| row.account == account }.treatment
    end
end
