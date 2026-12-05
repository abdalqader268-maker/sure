class ZakatController < ApplicationController
  # Used when today's market price cannot be fetched.
  DEFAULT_METAL_PRICES = { "gold" => 100, "silver" => 1.5 }.freeze
  MAX_QUESTION_LENGTH = 500

  before_action :set_assessment

  before_action :set_breadcrumbs

  def show
  end

  # Answers in place on the Zakat page; the ask forms opt out of Turbo so this
  # plain render replaces the page.
  def ask
    question = params[:question].to_s.strip.first(MAX_QUESTION_LENGTH)
    return redirect_to(zakat_path(@query)) if question.blank?
    return redirect_to(zakat_path(@query), alert: t(".ai_unavailable")) unless Current.user.ai_enabled?

    @answer = Zakat::Assistant.new(@assessment, hawl: @hawl, family: Current.family).ask(question)
    render :show
  end

  private
    def set_breadcrumbs
      @breadcrumbs = [ [ t("breadcrumbs.home"), root_path ], [ t("breadcrumbs.zakat"), nil ] ]
    end

    def set_assessment
      @metal_quotes = Zakat::MetalPrices.new(currency: Current.family.currency).quotes

      @query = {
        madhab: params[:madhab].presence_in(Zakat::Assessment::MADHABS) || "hanafi",
        nisab_basis: params[:nisab_basis].presence_in(Zakat::Assessment::NISAB_BASES) || "gold",
        gold_price: amount_param(:gold_price, default_metal_price("gold")),
        silver_price: amount_param(:silver_price, default_metal_price("silver")),
        extra: amount_param(:extra, 0),
        past_zakat: amount_param(:past_zakat, 0),
        retirement: params[:retirement].presence_in(Zakat::Assessment::RETIREMENT_OPTIONS) || "full",
        shares: params[:shares].presence_in(Zakat::Assessment::SHARES_OPTIONS) || "market",
        intent: intent_params,
        ownership: ownership_params
      }

      @assessment = Zakat::Assessment.new(
        accounts: Current.user.accessible_accounts.visible.included_in_reports.alphabetically.to_a,
        currency: Current.family.currency,
        madhab: @query[:madhab],
        nisab_basis: @query[:nisab_basis],
        metal_prices: { "gold" => @query[:gold_price], "silver" => @query[:silver_price] },
        extra: @query[:extra],
        intents: @query[:intent],
        retirement: @query[:retirement],
        shares: @query[:shares],
        ownership: @query[:ownership],
        past_zakat: @query[:past_zakat]
      )

      # Carry the capped extra forward, so the input and links show what counts.
      @query[:extra] = plain_amount(@assessment.extra.amount)

      @hawl = Zakat::Hawl.new(@assessment)
    end

    # account id => intent, keeping only known intents.
    def intent_params
      raw = params[:intent]
      return {} unless raw.respond_to?(:permit)

      raw.permit(*raw.keys).to_h
        .select { |id, intent| id.to_s.match?(/\A[\w-]+\z/) && intent.in?(Zakat::Assessment::INTENTS) }
    end

    # account id => the user's share in percent, keeping only shares below
    # 100 (the default) so links stay short.
    def ownership_params
      raw = params[:ownership]
      return {} unless raw.respond_to?(:permit)

      raw.permit(*raw.keys).to_h
        .select { |id, percent| id.to_s.match?(/\A[\w-]+\z/) && percent.to_s.match?(/\A\d{1,3}\z/) && percent.to_i < 100 }
        .transform_values(&:to_i)
    end

    # Today's market price per gram, or the fixed fallback.
    def default_metal_price(metal)
      @metal_quotes[metal]&.per_gram || DEFAULT_METAL_PRICES[metal]
    end

    # A non-negative decimal as a plain string ("100", "1.5"), so it
    # round-trips through links and reads cleanly in the inputs.
    def amount_param(key, default)
      value = params[key].to_s.strip
      plain_amount(value.blank? ? default.to_d : [ value.to_d, 0 ].max)
    end

    def plain_amount(amount)
      amount.frac.zero? ? amount.to_i.to_s : amount.to_s("F")
    end
end
