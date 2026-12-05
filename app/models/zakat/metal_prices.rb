# Today's gold and silver prices per gram, in the family currency.
#
# Prices come from Yahoo Finance, which Sure already uses without an API key.
# Yahoo has no gold or silver currency pair, so the prices are the gold and
# silver futures (COMEX), quoted in USD per troy ounce; they usually sit within
# about 1% of the spot price. A metal with no price, or no exchange rate to the
# family currency, is left out so the caller can fall back to a manual price.
class Zakat::MetalPrices
  SYMBOLS = { "gold" => "GC=F", "silver" => "SI=F" }.freeze
  GRAMS_PER_OUNCE = BigDecimal("31.1034768")
  CACHE_TTL = 6.hours
  # After a failed or partial fetch, wait this long before asking Yahoo again.
  RETRY_AFTER = 10.minutes

  Quote = Data.define(:per_gram, :date)

  # Kept in process memory rather than Rails.cache, so prices are reused even
  # where Rails.cache is a null store (development), and Yahoo's rate limit is
  # not hit on every page load.
  def self.cache
    @cache ||= ActiveSupport::Cache::MemoryStore.new(size: 1.megabyte)
  end

  def initialize(currency:, date: Date.current)
    @currency = currency
    @date = date
  end

  # metal => Quote, for the metals with a price.
  def quotes
    @quotes ||= usd_quotes.filter_map do |metal, (per_gram, date)|
      rate = usd_rate
      [ metal, Quote.new(per_gram: (per_gram * rate).round(2), date: date) ] if rate
    end.to_h
  end

  private
    # metal => [USD per gram, price date]. A metal Yahoo does not return now
    # keeps its last known price, which shows its own date.
    def usd_quotes
      cache = self.class.cache
      cached = cache.read("today/#{@date}")
      return cached if cached

      fresh = SYMBOLS.filter_map do |metal, symbol|
        price = fetch(symbol)
        [ metal, [ price.price.to_d / GRAMS_PER_OUNCE, price.date ] ] if price
      end.to_h

      quotes = (cache.read("last") || {}).merge(fresh)
      cache.write("last", quotes) if fresh.any?
      cache.write("today/#{@date}", quotes, expires_in: fresh.size == SYMBOLS.size ? CACHE_TTL : RETRY_AFTER)
      quotes
    end

    def fetch(symbol)
      response = Provider::YahooFinance.new.fetch_security_price(symbol: symbol, date: @date)
      response.data if response.success? && response.data&.price.to_d.positive?
    rescue StandardError => e
      Rails.logger.warn("Zakat metal price for #{symbol} failed: #{e.message}")
      nil
    end

    def usd_rate
      return 1 if @currency == "USD"

      @usd_rate ||= ExchangeRate.rates_for([ "USD" ], to: @currency, date: @date)["USD"]
    end
end
