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

  # Assets whose ruling depends on what the owner holds them for. Without a
  # stated intent, property and vehicles count as personal use and other
  # assets are left for review.
  INTENT_TYPES = %w[Property Vehicle OtherAsset].freeze
  INTENTS = %w[personal for_sale investment jewelry_worn jewelry_saved owed_to_me owed_doubtful].freeze
  # Intents that only make sense for other assets (jewellery, a loan given).
  OTHER_ASSET_INTENTS = %w[jewelry_worn jewelry_saved owed_to_me owed_doubtful].freeze
  JEWELRY_INTENTS = %w[jewelry_worn jewelry_saved].freeze

  # Retirement accounts: zakat on the full value, on what could be withdrawn
  # today after penalty and tax, or none until the money is accessible.
  RETIREMENT_OPTIONS = %w[full accessible exempt].freeze
  RETIREMENT_SUBTYPES = %w[roth_401k roth_ira].freeze
  ACCESSIBLE_SHARE = BigDecimal("0.7")

  # Shares held long term: zakat on the market value, or on the zakatable
  # assets behind them, which AAOIFI estimates at about 30% of the value.
  SHARES_OPTIONS = %w[market long_term].freeze
  LONG_TERM_SHARE = BigDecimal("0.3")

  # Zakat is due on each person's own wealth, while Sure shows a household's
  # accounts. The user's share of each account, in percent.
  OWNERSHIP_OPTIONS = [ 100, 75, 50, 25, 0 ].freeze

  # share is the part of the value counted; below 1 only for the options above.
  Row = Data.define(:account, :value, :treatment, :share)
  Category = Data.define(:accountable_type, :rows, :total, :counted, :zakat)

  attr_reader :accounts, :madhab, :nisab_basis, :currency, :retirement, :shares

  def initialize(accounts:, currency:, madhab:, nisab_basis:, metal_prices:, extra: 0, intents: {},
                 retirement: "full", shares: "market", ownership: {}, past_zakat: 0)
    @accounts = accounts
    @currency = currency
    @madhab = madhab
    @nisab_basis = nisab_basis
    @metal_prices = metal_prices.transform_values(&:to_d)
    @requested_extra = [ extra.to_d, 0 ].max
    @intents = intents.to_h.transform_keys(&:to_s).select { |_, intent| intent.in?(INTENTS) }
    @retirement = retirement.presence_in(RETIREMENT_OPTIONS) || "full"
    @shares = shares.presence_in(SHARES_OPTIONS) || "market"
    @ownership = ownership.to_h.to_h { |id, percent| [ id.to_s, percent.to_i ] }
      .select { |_, percent| percent.between?(0, 100) }
    @past_zakat = [ past_zakat.to_d, 0 ].max
  end

  # Zakat from past years that is still unpaid. It is a debt owed to the poor:
  # schools that deduct debts deduct it too, and Shafi'is do not.
  def past_zakat
    money(@past_zakat)
  end

  def past_zakat_deducted?
    @past_zakat.positive? && debt_treatment == :deductible
  end

  # The user's share of the account, in percent.
  def ownership_for(account)
    @ownership.fetch(account.id.to_s, 100)
  end

  def owned_fraction(account)
    BigDecimal(ownership_for(account)) / 100
  end

  # Accounts the owner can state an intent for, in display order.
  def intent_accounts
    @accounts.select { |account| account.accountable_type.in?(INTENT_TYPES) }
  end

  def intent_for(account)
    @intents[account.id.to_s]
  end

  def intents_for(account)
    account.accountable_type == "OtherAsset" ? INTENTS : INTENTS - OTHER_ASSET_INTENTS
  end

  def retirement?(account)
    return false unless account.accountable_type == "Investment"

    account.subtype.in?(RETIREMENT_SUBTYPES) ||
      Investment::SUBTYPES.dig(account.subtype, :tax_treatment) == :tax_deferred
  end

  # How an asset is treated while its balance is positive.
  def asset_treatment(account)
    type = account.accountable_type

    if madhab == "hanafi" && account.subtype.in?(MINOR_SUBTYPES)
      :exempt
    elsif (intent = intent_for(account)) && type.in?(INTENT_TYPES) && intent.in?(intents_for(account))
      treatment_for_intent(intent)
    elsif retirement?(account) && retirement == "exempt"
      :deferred
    elsif type.in?(ZAKATABLE_TYPES)
      :zakatable
    elsif type.in?(EXEMPT_TYPES)
      :exempt
    else
      :review
    end
  end

  # Debts reduce zakatable wealth, except for Shafi'is.
  def debt_treatment
    madhab == "shafii" ? :not_deducted : :deductible
  end

  # The part of a zakatable account's value that is counted.
  def share_for(account)
    return 1 unless account.accountable_type == "Investment"

    if retirement?(account)
      retirement == "accessible" ? ACCESSIBLE_SHARE : 1
    else
      shares == "long_term" ? LONG_TERM_SHARE : 1
    end
  end

  def rows
    @rows ||= @accounts.map do |account|
      treatment = treatment_for(account)
      share = treatment == :zakatable ? share_for(account) : 1
      Row.new(account: account, value: money(value_of(account)), treatment: treatment, share: share)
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
    debts += @past_zakat if past_zakat_deducted?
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
    # An asset with a negative balance, such as an overdrawn bank account, is
    # money owed, so it counts as a debt.
    def treatment_for(account)
      if account.liability? || account.balance.to_d.negative?
        debt_treatment
      else
        asset_treatment(account)
      end
    end

    # Goods held for sale and assets held as investments are zakatable at
    # their value. Jewellery worn as adornment is zakatable for Hanafis only;
    # jewellery kept as savings is zakatable for every school. Money lent to
    # someone who will repay it is zakatable as if it were held; money that may
    # never come back owes nothing until it is repaid.
    def treatment_for_intent(intent)
      case intent
      when "personal" then :exempt
      when "owed_doubtful" then :on_repayment
      when "jewelry_worn" then madhab == "hanafi" ? :zakatable : :exempt
      else :zakatable
      end
    end

    # What a category adds to (or, for debts, takes from) the zakatable base.
    # Nil where the school's deduction is not per category: Shafi'i deducts
    # nothing and Maliki deducts only what exempt assets cannot cover.
    def counted_for(type_rows, total)
      if type_rows.first.account.liability?
        money(-total) if madhab.in?(%w[hanafi hanbali])
      else
        overdrawn = madhab.in?(%w[hanafi hanbali]) ? sum_rows(type_rows, :deductible) : 0
        money(sum_rows(type_rows, :zakatable) - overdrawn)
      end
    end

    # The part of the zakat due that comes from this category's zakatable
    # assets. Debts lower every asset's share in proportion, so the shares add
    # up to the zakat due. Nil for debts, which pay no zakat themselves.
    def zakat_share_for(type_rows)
      return nil if type_rows.first.account.liability?

      zakatable = sum_rows(type_rows, :zakatable)
      base = sum_of(:zakatable)
      money(base.positive? ? (zakat_due.amount * zakatable / base).round(2) : 0)
    end

    def sum_of(treatment)
      sum_rows(rows, treatment)
    end

    # Counted value of the rows with this treatment: zakatable rows count only
    # their share.
    def sum_rows(some_rows, treatment)
      some_rows.select { |row| row.treatment == treatment }.sum(BigDecimal(0)) { |row| row.value.amount * row.share }
    end

    # The user's share of the balance, in the family currency. An account with
    # no rate is left out rather than counted at 1, as
    # Accountable.balance_money does.
    def value_of(account)
      balance = account.balance.to_d.abs * owned_fraction(account)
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
