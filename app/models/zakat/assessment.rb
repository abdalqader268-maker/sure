# First-pass zakat estimate over a user's accounts, one madhab at a time.
#
# Preview only: every account is classified by its type and subtype alone, and
# assets that need the user's intent (OtherAsset, property held for sale) are
# flagged for review instead of guessed. See docs/zakat/research.md for the
# rulings behind each rule.
class Zakat::Assessment
  MADHABS = %w[hanafi maliki shafii hanbali].freeze
  NISAB_BASES = %w[gold silver].freeze
  NISAB_GRAMS = { "gold" => 85, "silver" => 595 }.freeze
  RATE = BigDecimal("0.025")

  # Wealth owned by a child; Hanafis do not levy zakat on a minor.
  MINOR_SUBTYPES = %w[ugma utma ssy].freeze

  ZAKATABLE_TYPES = %w[Depository Investment Crypto].freeze
  EXEMPT_TYPES = %w[Property Vehicle].freeze

  Row = Data.define(:account, :value, :treatment)
  Category = Data.define(:accountable_type, :rows, :total, :counted, :zakat)

  attr_reader :madhab, :nisab_basis, :currency

  def initialize(accounts:, currency:, madhab:, nisab_basis:, metal_prices:, extra: 0)
    @accounts = accounts
    @currency = currency
    @madhab = madhab
    @nisab_basis = nisab_basis
    @metal_prices = metal_prices.transform_values(&:to_d)
    @requested_extra = [ extra.to_d, 0 ].max
  end

  def rows
    @rows ||= @accounts.map do |account|
      Row.new(account: account, value: money(value_of(account)), treatment: treatment_for(account))
    end
  end

  # One entry per account type present, in Sure's usual type order.
  def categories
    @categories ||= rows.group_by { |row| row.account.accountable_type }
      .sort_by { |type, _| Accountable::TYPES.index(type) || Accountable::TYPES.size }
      .map do |type, type_rows|
        total = type_rows.sum(BigDecimal(0)) { |row| row.value.amount }
        Category.new(accountable_type: type, rows: type_rows, total: money(total),
                     counted: counted_for(type_rows, total), zakat: zakat_share_for(type_rows))
      end
  end

  def zakatable_total
    money(sum_of(:zakatable))
  end

  # Maliki: debts are first set against non-zakatable assets the owner could
  # sell; only the part those cannot cover reduces zakatable wealth.
  def deductions_total
    debts = sum_of(:deductible)
    debts = [ debts - sum_of(:exempt), 0 ].max if madhab == "maliki"
    money(debts)
  end

  def net_total
    money([ zakatable_total.amount - deductions_total.amount, 0 ].max)
  end

  def nisab_grams
    NISAB_GRAMS.fetch(nisab_basis)
  end

  def nisab
    money(@metal_prices.fetch(nisab_basis, 0) * nisab_grams)
  end

  def above_nisab?
    nisab.amount.positive? && net_total.amount >= nisab.amount
  end

  def zakat_due
    money(above_nisab? ? net_total.amount * RATE : 0)
  end

  # The obligatory amount is fixed; anything the user adds is voluntary charity,
  # and together they cannot exceed the net wealth the user actually has.
  def max_extra
    money([ net_total.amount - zakat_due.amount, 0 ].max.floor(2))
  end

  def extra
    money([ @requested_extra, max_extra.amount ].min)
  end

  def extra_capped?
    @requested_extra > max_extra.amount
  end

  def total_to_give
    money(zakat_due.amount + extra.amount)
  end

  # System instructions for the zakat assistant: this page's figures, stated
  # plainly (including whether the nisab is met) so the answer cannot contradict them.
  def assistant_instructions
    nisab_status = above_nisab? ? "ABOVE the nisab, so zakat is due" : "BELOW the nisab, so no zakat is due"

    <<~PROMPT
      You answer short questions about zakat inside a personal finance app.
      Use only these figures from the user's Zakat page; do not recompute or contradict them:
      - School of law: #{madhab.capitalize}
      - Nisab: #{nisab.format} (#{nisab_grams} g of #{nisab_basis})
      - Zakatable assets: #{zakatable_total.format}
      - Debts deducted: #{deductions_total.format}
      - Net zakatable wealth: #{net_total.format}, which is #{nisab_status}
      - Zakat due (2.5%): #{zakat_due.format}
      Follow the #{madhab.capitalize} school and say briefly when the other schools differ.
      Answer in 3 to 5 short sentences, in the language of the question. No headings or tables.
    PROMPT
  end

  private
    def treatment_for(account)
      type = account.accountable_type

      if account.liability?
        madhab == "shafii" ? :not_deducted : :deductible
      elsif madhab == "hanafi" && account.subtype.in?(MINOR_SUBTYPES)
        :exempt
      elsif type.in?(ZAKATABLE_TYPES)
        :zakatable
      elsif type.in?(EXEMPT_TYPES)
        :exempt
      else
        :review
      end
    end

    # What a category adds to (or, for debts, takes from) the zakatable base.
    # Nil where the school's deduction is not per category: Shafi'i deducts
    # nothing and Maliki deducts only what exempt assets cannot cover.
    def counted_for(type_rows, total)
      if type_rows.first.account.liability?
        money(-total) if madhab.in?(%w[hanafi hanbali])
      else
        money(type_rows.select { |row| row.treatment == :zakatable }.sum(BigDecimal(0)) { |row| row.value.amount })
      end
    end

    # The part of the zakat due that comes from this category's zakatable
    # assets. Debts lower every asset's share in proportion, so the shares add
    # up to the zakat due. Nil for debts, which pay no zakat themselves.
    def zakat_share_for(type_rows)
      return nil if type_rows.first.account.liability?

      zakatable = type_rows.select { |row| row.treatment == :zakatable }.sum(BigDecimal(0)) { |row| row.value.amount }
      base = sum_of(:zakatable)
      money(base.positive? ? (zakat_due.amount * zakatable / base).round(2) : 0)
    end

    def sum_of(treatment)
      rows.select { |row| row.treatment == treatment }.sum(BigDecimal(0)) { |row| row.value.amount }
    end

    # Balance in the family currency. An account with no rate is left out
    # rather than counted at 1, as Accountable.balance_money does.
    def value_of(account)
      balance = account.balance.to_d.abs
      return balance if account.currency == currency

      rate = rates[account.currency]
      rate ? balance * rate : 0
    end

    def rates
      @rates ||= begin
        foreign = @accounts.map(&:currency).uniq - [ currency ]
        ExchangeRate.rates_for(foreign, to: currency, date: Date.current)
      end
    end

    def money(amount)
      Money.new(amount, currency)
    end
end
