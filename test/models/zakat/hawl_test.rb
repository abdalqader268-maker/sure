require "test_helper"

class Zakat::HawlTest < ActiveSupport::TestCase
  # Gold at 40 puts the nisab at 85 g x 40 = 3,400; the checking account's
  # current balance is 5,000.
  GOLD_PRICE = 40

  setup do
    @today = Date.current
    @checking = accounts(:depository)
    @card = accounts(:credit_card)
    @vehicle = accounts(:vehicle)
    Balance.where(account: [ @checking, @card, @vehicle ]).delete_all
  end

  test "complete when the nisab was held every day of the lunar year" do
    history @checking, 400 => 5000

    Zakat::Assessment::MADHABS.each do |madhab|
      hawl = hawl_for([ @checking ], madhab: madhab)
      assert_equal :complete, hawl.status, madhab
      assert_equal @today - Zakat::Hawl::LUNAR_YEAR_DAYS, hawl.began_on
    end
  end

  test "a dip below the nisab restarts the hawl for the non-Hanafi schools" do
    history @checking, 400 => 5000, 200 => 1000, 150 => 5000

    %w[maliki shafii hanbali].each do |madhab|
      hawl = hawl_for([ @checking ], madhab: madhab)
      assert_equal :running, hawl.status, madhab
      assert_equal @today - 151, hawl.broken_on
      assert_equal @today - 150, hawl.began_on
      assert_equal @today - 150 + Zakat::Hawl::LUNAR_YEAR_DAYS, hawl.due_on
      assert_equal Zakat::Hawl::LUNAR_YEAR_DAYS - 150, hawl.days_left
    end
  end

  test "a dip below the nisab does not break a Hanafi hawl" do
    history @checking, 400 => 5000, 200 => 1000, 150 => 5000

    hawl = hawl_for([ @checking ], madhab: "hanafi")

    assert_equal :complete, hawl.status
    assert_equal @today - 200, hawl.dipped_on
    assert_nil hawl.broken_on
  end

  test "wealth wiped out mid-year breaks a Hanafi hawl" do
    history @checking, 400 => 5000, 200 => 0, 150 => 5000

    hawl = hawl_for([ @checking ], madhab: "hanafi")

    assert_equal :running, hawl.status
    assert_equal @today - 151, hawl.broken_on
    assert_equal @today - 150, hawl.began_on
  end

  test "the hawl counts only the user's share of past balances" do
    history @checking, 400 => 5000, 200 => 4000, 150 => 5000

    # 4,000 is above the 3,400 nisab, but 80% of it (3,200) is below.
    assert_equal :complete, hawl_for([ @checking ], madhab: "shafii").status
    hawl = hawl_for([ @checking ], madhab: "shafii", ownership: { @checking.id => 80 })
    assert_equal :running, hawl.status
    assert_equal @today - 151, hawl.broken_on
  end

  test "an overdrawn day breaks a Hanafi hawl" do
    history @checking, 400 => 5000, 200 => -1000, 150 => 5000

    hawl = hawl_for([ @checking ], madhab: "hanafi")

    assert_equal :running, hawl.status
    assert_equal @today - 151, hawl.broken_on
    assert_equal @today - 150, hawl.began_on
  end

  test "a Hanafi hawl starts when the nisab is reached if the year began below it" do
    history @checking, 400 => 1000, 300 => 5000

    hawl = hawl_for([ @checking ], madhab: "hanafi")

    assert_equal :running, hawl.status
    assert_nil hawl.broken_on
    assert_equal @today - 300, hawl.began_on
  end

  test "no hawl runs while net wealth is below the nisab" do
    history @checking, 400 => 5000

    hawl = hawl_for([ @checking ], madhab: "hanafi", gold_price: 100)

    assert_equal :below_nisab, hawl.status
    assert_nil hawl.due_on
  end

  test "cannot be checked when history is shorter than a lunar year" do
    history @checking, 100 => 5000

    hawl = hawl_for([ @checking ], madhab: "shafii")

    assert_equal :short_history, hawl.status
    assert_equal @today - 100, hawl.history_starts_on
  end

  test "a break inside short history still shows the hawl as running" do
    history @checking, 100 => 5000, 50 => 100, 40 => 5000

    hawl = hawl_for([ @checking ], madhab: "shafii")

    assert_equal :running, hawl.status
    assert_equal @today - 40, hawl.began_on
  end

  test "accounts without any history are counted at today's balance" do
    hawl = hawl_for([ @checking ], madhab: "hanbali")

    assert_equal :short_history, hawl.status
    assert_nil hawl.history_starts_on
    assert_equal [ @checking ], hawl.undated_accounts
  end

  test "money gained during the year is split out for the non-Hanafi schools" do
    history @checking, 400 => 4000, 100 => 5000

    hawl = hawl_for([ @checking ], madhab: "shafii")

    assert_equal :complete, hawl.status
    assert_equal Money.new(4000, "USD"), hawl.held_all_year
    assert_equal Money.new(1000, "USD"), hawl.gained_during_year
    assert_equal Money.new(100, "USD"), hawl.zakat_on_held
  end

  test "debts are deducted day by day for schools that deduct them" do
    history @checking, 400 => 5000
    history @card, 400 => 0, 100 => 2000

    # Net was 5,000 - 2,000 = 3,000, below the nisab, until today's card balance of 1,000.
    hanbali = hawl_for([ @checking, @card ], madhab: "hanbali")
    assert_equal :running, hanbali.status
    assert_equal @today - 1, hanbali.broken_on
    assert_equal @today, hanbali.began_on

    # Shafi'is do not deduct debts, so the hawl is untouched.
    assert_equal :complete, hawl_for([ @checking, @card ], madhab: "shafii").status
  end

  test "Maliki sets debts against exempt assets first, each day" do
    history @checking, 400 => 5000
    history @card, 400 => 0, 100 => 2000
    history @vehicle, 400 => 18000

    assert_equal :complete, hawl_for([ @checking, @card, @vehicle ], madhab: "maliki").status
  end

  test "exempt assets keep their first value before their history starts" do
    history @checking, 400 => 5000
    history @card, 400 => 0, 100 => 2000
    history @vehicle, 10 => 18000

    hawl = hawl_for([ @checking, @card, @vehicle ], madhab: "maliki")

    assert_equal :complete, hawl.status
    assert_equal [ @vehicle ], hawl.partial_accounts
  end

  test "for the other schools the hawl starts on the day the nisab is reached" do
    history @checking, 400 => 1000, 100 => 5000

    hawl = hawl_for([ @checking ], madhab: "hanbali")

    assert_equal :running, hawl.status
    assert_equal @today - 100, hawl.began_on
    assert_empty hawl.partial_accounts
  end

  test "the last day matches the assessment's net wealth" do
    history @checking, 400 => 4000
    history @card, 400 => 500

    hawl = hawl_for([ @checking, @card ], madhab: "hanafi")

    assert_equal hawl.assessment.net_total, hawl.held_all_year + hawl.gained_during_year
  end

  test "the summary tells the assistant whether zakat is due" do
    history @checking, 400 => 5000, 200 => 1000, 150 => 5000

    running = hawl_for([ @checking ], madhab: "shafii").summary
    assert_match "NOT complete", running
    assert_match "Paying early is allowed", running
    assert_match "Hawl complete", hawl_for([ @checking ], madhab: "hanafi").summary
  end

  private
    def history(account, points)
      points.each do |days_ago, amount|
        account.balances.create!(date: @today - days_ago, balance: amount, currency: account.currency)
      end
    end

    def hawl_for(accounts, madhab:, gold_price: GOLD_PRICE, ownership: {})
      assessment = Zakat::Assessment.new(
        accounts: accounts, currency: "USD", madhab: madhab, nisab_basis: "gold",
        metal_prices: { "gold" => gold_price, "silver" => 1 }, ownership: ownership
      )
      Zakat::Hawl.new(assessment, as_of: @today)
    end
end
