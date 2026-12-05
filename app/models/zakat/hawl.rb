# Checks the hawl, the lunar year zakatable wealth must be held before zakat on
# it is due, against Sure's daily balance history.
#
# Every school requires the hawl for money and investments; they differ in what
# breaks it and in how money gained during the year is treated:
# - Hanafi: only the two ends of the year count. Dropping below the nisab in
#   between does not break the hawl; losing all the wealth does. Money gained
#   during the year joins the running hawl.
# - Maliki, Shafi'i, Hanbali: the nisab must be held every day; dropping below
#   it restarts the hawl. Money gained during the year starts its own hawl, so
#   only the year's lowest net wealth has completed one.
#
# Each day's net wealth follows the assessment's rules (treatments, debt
# deduction per school), at today's nisab and exchange rates.
class Zakat::Hawl
  LUNAR_YEAR_DAYS = 354
  COUNTED_TREATMENTS = %i[zakatable deductible exempt].freeze

  attr_reader :assessment, :as_of

  def initialize(assessment, as_of: Date.current)
    @assessment = assessment
    @as_of = as_of
  end

  # :below_nisab, :complete, :running (started during the year), or
  # :short_history (Sure's balances do not reach back a full lunar year).
  def status
    @status ||= if !assessment.above_nisab? || began_on.nil?
      :below_nisab
    elsif broken_on
      :running
    elsif scan_from > start_date
      :short_history
    elsif began_on == start_date
      :complete
    else
      :running
    end
  end

  def start_date
    as_of - LUNAR_YEAR_DAYS
  end

  def hanafi?
    assessment.madhab == "hanafi"
  end

  # The first day of the current hawl, as far as the history shows.
  def began_on
    scan[:began_on]
  end

  # The latest day that broke the hawl: wealth wiped out (Hanafi) or below the
  # nisab (other schools).
  def broken_on
    scan[:broken_on]
  end

  def due_on
    began_on + LUNAR_YEAR_DAYS if status == :running
  end

  def days_left
    (due_on - as_of).to_i if due_on
  end

  # Hanafi only: the first day of the current hawl when wealth was below the
  # nisab without being wiped out, which does not break a Hanafi hawl.
  def dipped_on
    return unless hanafi? && began_on

    series.find { |date, net| date > began_on && net.positive? && net < nisab_amount }&.first
  end

  # Lowest net wealth since the hawl began: for the non-Hanafi schools, the
  # part that has completed the hawl.
  def held_all_year
    money(hawl_series.map(&:last).min || 0)
  end

  # Net wealth gained during the hawl. Hanafis add it to the running hawl; the
  # other schools give it its own.
  def gained_during_year
    money([ assessment.net_total.amount - held_all_year.amount, 0 ].max)
  end

  def zakat_on_held
    money(held_all_year.amount * Zakat::Assessment::RATE)
  end

  # Accounts with no balance history, counted at today's balance for every day.
  def undated_accounts
    counted_rows.map(&:account).reject { |account| history.key?(account.id) }
  end

  # Accounts whose balance history starts partway through the year.
  def partial_accounts
    counted_rows.map(&:account).select do |account|
      first = history[account.id]&.first&.first
      first && first > scan_from
    end
  end

  # First day of balance history Sure holds for the counted accounts.
  def history_starts_on
    @history_starts_on ||= dated_balances.minimum(:date)
  end

  # A one-line summary of the hawl for the assistant's instructions.
  def summary
    case status
    when :complete
      line = "Hawl complete: the nisab has been held for a full lunar year (since #{long(start_date)}), so zakat is due now."
      line += " Lowest net wealth during the year was #{held_all_year.format}; the #{gained_during_year.format} gained during the year has its own hawl." unless hanafi?
      line
    when :running
      "Hawl NOT complete: it began on #{long(began_on)} and completes on #{long(due_on)}, in #{days_left} days. " \
        "Zakat is NOT due until then; the zakat due figure is what it would be today. " \
        "Paying early is allowed by the Hanafi, Shafi'i and Hanbali schools once the nisab is owned; the Maliki school generally does not allow it."
    when :short_history
      "Hawl unknown: balance history does not cover a full lunar year, so it cannot be checked."
    else
      "No hawl running: net wealth is below the nisab."
    end
  end

  private
    # Assets count by their asset treatment, so a bank account overdrawn today
    # still counts on the days it was in credit.
    def counted_rows
      @counted_rows ||= assessment.rows.select do |row|
        row.treatment.in?(COUNTED_TREATMENTS) || asset_treatment(row).in?(COUNTED_TREATMENTS)
      end
    end

    def asset_treatment(row)
      row.account.liability? ? row.treatment : assessment.asset_treatment(row.account)
    end

    # Adds one day's value to that day's totals: an asset below zero is a debt
    # that day, and a zakatable asset counts only its share.
    def add_value(totals, row, value)
      if row.account.liability?
        totals[row.treatment] += value.abs
      elsif value.negative?
        totals[assessment.debt_treatment] += -value
      else
        treatment = asset_treatment(row)
        share = treatment == :zakatable ? assessment.share_for(row.account) : 1
        totals[treatment] += value * share
      end
    end

    def nisab_amount
      assessment.nisab.amount
    end

    # Wealth is scanned from the start of the lunar year, or from the first day
    # of history when Sure's balances begin later.
    def scan_from
      return as_of if history_starts_on.nil?

      [ start_date, history_starts_on ].max
    end

    # Walks the year: a breaking day clears the hawl; the next day at or above
    # the nisab starts a new one.
    def scan
      @scan ||= series.each_with_object({ began_on: nil, broken_on: nil }) do |(date, net), state|
        if breaks_hawl?(net)
          state[:began_on] = nil
          state[:broken_on] = date
        elsif state[:began_on].nil? && net >= nisab_amount
          state[:began_on] = date
        end
      end
    end

    def breaks_hawl?(net)
      hanafi? ? net <= 0 : net < nisab_amount
    end

    def hawl_series
      began_on ? series.select { |date, _| date >= began_on } : series
    end

    # [date, net wealth] for each day from scan_from to as_of. Today uses the
    # accounts' current balances, so the last day matches the assessment.
    def series
      @series ||= begin
        dates = (scan_from..as_of).to_a
        totals = dates.map { Hash.new(BigDecimal(0)) }

        counted_rows.each do |row|
          daily_values(row, dates).each_with_index { |value, i| add_value(totals[i], row, value) }
        end

        dates.zip(totals.map { |day| net_of(day) })
      end
    end

    def net_of(day)
      debts = day[:deductible]
      debts = [ debts - day[:exempt], 0 ].max if assessment.madhab == "maliki"
      [ day[:zakatable] - debts, 0 ].max
    end

    # The account's value on each date, carrying the last known balance
    # forward. Before its first balance, money and debts count as zero (they
    # started then), while exempt assets such as a house keep their first
    # value: they existed, Sure just has no record of them yet. Asset values
    # keep their sign, so an overdrawn day shows as negative.
    def daily_values(row, dates)
      today = row.account.balance.to_d.negative? ? -row.value.amount : row.value.amount
      points = history[row.account.id]
      return Array.new(dates.size, today) if points.nil?

      rate = rate_for(row.account) * assessment.owned_fraction(row.account)
      index = -1
      current = asset_treatment(row) == :exempt ? points.first.last * rate : BigDecimal(0)

      dates.map do |date|
        next today if date == as_of

        index += 1 while index + 1 < points.size && points[index + 1].first <= date
        current = points[index].last * rate if index >= 0
        current
      end
    end

    # account id => [[date, balance], ...] in date order, from the last balance
    # before scan_from up to as_of.
    def history
      @history ||= begin
        in_range = dated_balances.where(date: scan_from..as_of)
        before = dated_balances.where("balances.date < ?", scan_from)
          .select("DISTINCT ON (balances.account_id) balances.id")
          .order("balances.account_id, balances.date DESC")

        Balance.where(id: in_range.select(:id)).or(Balance.where(id: before))
          .order(:date)
          .pluck(:account_id, :date, :balance)
          .group_by(&:first)
          .transform_values { |rows| rows.map { |_, date, balance| [ date, balance.to_d ] } }
      end
    end

    # Balances recorded in each account's own currency.
    def dated_balances
      Balance.joins(:account)
        .where(account_id: counted_rows.map { |row| row.account.id })
        .where("balances.currency = accounts.currency")
    end

    def rate_for(account)
      return 1 if account.currency == assessment.currency

      rates[account.currency] || 0
    end

    def rates
      @rates ||= begin
        foreign = counted_rows.map { |row| row.account.currency }.uniq - [ assessment.currency ]
        ExchangeRate.rates_for(foreign, to: assessment.currency, date: Date.current)
      end
    end

    def money(amount)
      Money.new(amount, assessment.currency)
    end

    def long(date)
      date.strftime("%B %-d, %Y")
    end
end
