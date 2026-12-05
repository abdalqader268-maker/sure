require "test_helper"

class Zakat::AssessmentOptionsTest < ActiveSupport::TestCase
  setup do
    @checking = accounts(:depository)
    @other = accounts(:other_asset)
    @brokerage = accounts(:investment)
  end

  test "an overdrawn bank account counts as a debt" do
    @checking.balance = -1000

    assert_equal :deductible, treatment(@checking, "hanafi")
    assert_equal :not_deducted, treatment(@checking, "shafii")
    assert_equal 1000, assessment("hanafi", [ @checking ]).deductions_total.amount
    assert_equal 0, assessment("hanafi", [ @checking ]).zakatable_total.amount
  end

  test "money owed to me is zakatable and only offered for other assets" do
    assert_equal :zakatable, treatment(@other, "maliki", intents: { @other.id => "owed_to_me" })
    assert_includes assessment("hanafi").intents_for(@other), "owed_to_me"
    assert_not_includes assessment("hanafi").intents_for(accounts(:property)), "owed_to_me"
  end

  test "retirement accounts count in full, at the withdrawable share, or not yet" do
    @brokerage.subtype = "401k"
    value = @brokerage.balance

    assert_equal value, zakatable(@brokerage, retirement: "full")
    assert_equal value * Zakat::Assessment::ACCESSIBLE_SHARE, zakatable(@brokerage, retirement: "accessible")
    assert_equal 0, zakatable(@brokerage, retirement: "exempt")
    assert_equal :deferred, treatment(@brokerage, "hanafi", retirement: "exempt")
  end

  test "roth accounts are retirement accounts and brokerage accounts are not" do
    @brokerage.subtype = "roth_ira"
    assert assessment("hanafi").retirement?(@brokerage)

    @brokerage.subtype = "brokerage"
    assert_not assessment("hanafi").retirement?(@brokerage)
    assert_equal :zakatable, treatment(@brokerage, "hanafi", retirement: "exempt")
  end

  test "long-term shares count at 30 percent of their value" do
    @brokerage.subtype = "brokerage"
    value = @brokerage.balance

    assert_equal value, zakatable(@brokerage, shares: "market")
    assert_equal value * Zakat::Assessment::LONG_TERM_SHARE, zakatable(@brokerage, shares: "long_term")
  end

  test "the shares option does not change retirement accounts" do
    @brokerage.subtype = "401k"

    assert_equal @brokerage.balance, zakatable(@brokerage, shares: "long_term")
  end

  test "unknown options fall back to the defaults" do
    a = assessment("hanafi", retirement: "bogus", shares: "bogus")

    assert_equal "full", a.retirement
    assert_equal "market", a.shares
  end

  private
    def assessment(madhab, accounts = [ @checking, @other, @brokerage ], intents: {}, retirement: "full", shares: "market")
      Zakat::Assessment.new(
        accounts: accounts, currency: "USD", madhab: madhab, nisab_basis: "gold",
        metal_prices: { "gold" => 40, "silver" => 1 }, intents: intents, retirement: retirement, shares: shares
      )
    end

    def treatment(account, madhab, **options)
      assessment(madhab, [ account ], **options).rows.first.treatment
    end

    def zakatable(account, **options)
      assessment("hanafi", [ account ], **options).zakatable_total.amount
    end
end
