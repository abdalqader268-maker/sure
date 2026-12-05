require "test_helper"

class Zakat::AssessmentOwnershipTest < ActiveSupport::TestCase
  setup do
    @checking = accounts(:depository)
    @card = accounts(:credit_card)
  end

  test "accounts are fully the user's by default" do
    a = assessment
    assert_equal 100, a.ownership_for(@checking)
    assert_equal @checking.balance, a.zakatable_total.amount
  end

  test "only the user's share of a balance is counted" do
    a = assessment(@checking.id => 50)

    assert_equal @checking.balance / 2, a.zakatable_total.amount
    assert_equal 50, a.ownership_for(@checking)
  end

  test "only the user's share of a debt is deducted" do
    a = assessment(@card.id => 50)

    assert_equal @card.balance / 2, a.deductions_total.amount
  end

  test "an account that is not the user's counts for nothing" do
    assert_equal 0, assessment(@checking.id => 0).zakatable_total.amount
  end

  test "a share can bring wealth below the nisab" do
    # Gold at 40 puts the nisab at 3,400; half of 5,000 is below it.
    assert assessment.above_nisab?
    assert_not assessment(@checking.id => 50, @card.id => 0).above_nisab?
  end

  test "shares outside 0 to 100 are ignored" do
    assert_equal 100, assessment(@checking.id => 150).ownership_for(@checking)
    assert_equal 100, assessment(@checking.id => -5).ownership_for(@checking)
  end

  private
    def assessment(ownership = {})
      Zakat::Assessment.new(
        accounts: [ @checking, @card ], currency: "USD", madhab: "hanafi", nisab_basis: "gold",
        metal_prices: { "gold" => 40 }, ownership: ownership
      )
    end
end
