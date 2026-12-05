require "test_helper"

class Zakat::MetalPricesTest < ActiveSupport::TestCase
  setup do
    @date = Date.current
    Zakat::MetalPrices.cache.clear
  end

  test "keeps the last known price when Yahoo fails later" do
    stub_price("GC=F", 3110.34768, date: @date - 1)
    stub_price("SI=F", 31.1034768, date: @date - 1)
    Zakat::MetalPrices.new(currency: "USD", date: @date - 1).quotes

    Provider::YahooFinance.any_instance.stubs(:fetch_security_price).raises(StandardError, "rate limit")
    quotes = Zakat::MetalPrices.new(currency: "USD", date: @date).quotes

    assert_equal BigDecimal("100"), quotes["gold"].per_gram
    assert_equal @date - 1, quotes["gold"].date
  end

  test "asks Yahoo once per day" do
    stub_price("GC=F", 3110.34768)
    stub_price("SI=F", 31.1034768)
    Zakat::MetalPrices.new(currency: "USD", date: @date).quotes

    Provider::YahooFinance.any_instance.expects(:fetch_security_price).never
    assert_equal BigDecimal("100"), Zakat::MetalPrices.new(currency: "USD", date: @date).quotes["gold"].per_gram
  end

  test "converts futures prices per troy ounce to prices per gram" do
    stub_price("GC=F", 3110.34768)
    stub_price("SI=F", 31.1034768)

    quotes = Zakat::MetalPrices.new(currency: "USD", date: @date).quotes

    assert_equal BigDecimal("100"), quotes["gold"].per_gram
    assert_equal BigDecimal("1"), quotes["silver"].per_gram
    assert_equal @date, quotes["gold"].date
  end

  test "converts to the family currency" do
    stub_price("GC=F", 3110.34768)
    stub_price("SI=F", 31.1034768)
    ExchangeRate.stubs(:rates_for).with([ "USD" ], to: "EUR", date: @date).returns({ "USD" => BigDecimal("0.9") })

    assert_equal BigDecimal("90"), Zakat::MetalPrices.new(currency: "EUR", date: @date).quotes["gold"].per_gram
  end

  test "leaves out metals with no price" do
    stub_price("GC=F", 3110.34768)
    Provider::YahooFinance.any_instance.stubs(:fetch_security_price).with(symbol: "SI=F", date: @date)
      .returns(Provider::Response.new(success?: false, data: nil, error: Provider::Error.new("down")))

    assert_equal %w[gold], Zakat::MetalPrices.new(currency: "USD", date: @date).quotes.keys
  end

  test "returns nothing when there is no exchange rate to the family currency" do
    stub_price("GC=F", 3110.34768)
    stub_price("SI=F", 31.1034768)
    ExchangeRate.stubs(:rates_for).returns({})

    assert_empty Zakat::MetalPrices.new(currency: "EUR", date: @date).quotes
  end

  test "returns nothing when the provider raises" do
    Provider::YahooFinance.any_instance.stubs(:fetch_security_price).raises(StandardError, "timeout")

    assert_empty Zakat::MetalPrices.new(currency: "USD", date: @date).quotes
  end

  private
    def stub_price(symbol, price, date: @date)
      data = Provider::SecurityConcept::Price.new(symbol: symbol, date: date, price: price, currency: "USD", exchange_operating_mic: nil)
      Provider::YahooFinance.any_instance.stubs(:fetch_security_price).with(symbol: symbol, date: date)
        .returns(Provider::Response.new(success?: true, data: data, error: nil))
    end
end
