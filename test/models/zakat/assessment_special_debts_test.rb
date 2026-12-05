require "test_helper"

class Zakat::AssessmentSpecialDebtsTest < ActiveSupport::TestCase
  setup do
    @checking = accounts(:depository)
    @other = accounts(:other_asset)
  end

  test "money that may not come back owes nothing until it is repaid" do
    Zakat::Assessment::MADHABS.each do |madhab|
      a = assessment(madhab, intents: { @other.id => "owed_doubtful" })
      assert_equal :on_repayment, a.rows.find { |row| row.account == @other }.treatment, madhab
      assert_equal @checking.balance, a.zakatable_total.amount, madhab
    end
  end

  test "the doubtful debt intent is only offered for other assets" do
    assert_includes assessment("hanafi").intents_for(@other), "owed_doubtful"
    assert_not_includes assessment("hanafi").intents_for(accounts(:property)), "owed_doubtful"
  end

  test "unpaid zakat from past years is deducted by the schools that deduct debts" do
    %w[hanafi hanbali].each do |madhab|
      a = assessment(madhab, past_zakat: 300)
      assert a.past_zakat_deducted?, madhab
      assert_equal 300, a.deductions_total.amount, madhab
      assert_equal @checking.balance - 300, a.net_total.amount, madhab
    end
  end

  test "Shafi'is do not deduct unpaid zakat from past years" do
    a = assessment("shafii", past_zakat: 300)

    assert_not a.past_zakat_deducted?
    assert_equal 0, a.deductions_total.amount
    assert_equal 300, a.past_zakat.amount
  end

  test "Malikis set unpaid zakat against exempt assets first" do
    property = accounts(:property)
    a = Zakat::Assessment.new(accounts: [ @checking, property ], currency: "USD", madhab: "maliki", nisab_basis: "gold",
                              metal_prices: { "gold" => 40 }, past_zakat: 300)

    assert_equal 0, a.deductions_total.amount
  end

  test "negative past zakat is ignored" do
    assert_equal 0, assessment("hanafi", past_zakat: -50).past_zakat.amount
  end

  private
    def assessment(madhab, intents: {}, past_zakat: 0)
      Zakat::Assessment.new(
        accounts: [ @checking, @other ], currency: "USD", madhab: madhab, nisab_basis: "gold",
        metal_prices: { "gold" => 40 }, intents: intents, past_zakat: past_zakat
      )
    end
end
