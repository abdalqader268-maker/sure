# Zakat research: rulings by madhab, mapped to Sure accounts

This document records the fiqh research behind the Zakat feature. It compares the
four Sunni schools (Hanafi, Maliki, Shafi'i, Hanbali) and the main contemporary
bodies (AAOIFI, the International Islamic Fiqh Academy, national fatwa bodies) on
every question the feature has to answer, then maps each Sure account type to a
ruling. Sections 5 to 7 record how the Zakat page (`app/models/zakat/`)
implements those rulings, what it does not do yet, and a worked example on
Sure's demo data.

> Scope: zakat on wealth (zakat al-mal) held in money, gold/silver, trade goods,
> investments and crypto. Zakat al-fitr, livestock, crops and mined minerals are
> out of scope because Sure has no records for them.

## Key findings

1. **The schools agree on the rate, the nisab and the need for a hawl.** 2.5% of
   net zakatable wealth, once it reaches 85 g of gold or 595 g of silver and has
   been held for a lunar year.
2. **Debts cause the largest difference.** On the same accounts, the zakat due
   can be over seven times higher in one school than another on Sure's demo
   data: Hanafi and Hanbali deduct debts in full, Maliki
   first sets them against exempt assets such as a home, and Shafi'i does not
   deduct them (§2.5, §7).
3. **The hawl is measured differently.** Hanafis check only the start and end of
   the year; the other schools need the nisab every day, which Sure's daily
   balance history makes it possible to check exactly (§2.2, §5).
4. **Intent decides several rulings.** The same house, car or jewellery is
   exempt or zakatable depending on why it is held, so the owner states the
   intent instead of the app guessing it (§2.6, §2.9).
5. **Modern assets follow contemporary bodies, not the classical schools.**
   Shares, retirement accounts, crypto and long-term loans rely on AAOIFI, the
   International Islamic Fiqh Academy and national fatwa bodies (§3).
6. **The tool is a calculator, not a fatwa.** It shows every rule it applied and
   tells users to confirm complex cases with a scholar they trust.

## 1. Rules all four schools agree on

| Rule | Detail | Basis |
|---|---|---|
| Rate | 2.5% (one fortieth) of zakatable wealth | Abu Dawud 1573: five dirhams on two hundred |
| Nisab for gold | 20 mithqal ≈ **85 g** of gold | Abu Dawud 1573; AAOIFI SS 35 |
| Nisab for silver | 200 dirhams ≈ **595 g** of silver | Abu Dawud 1573; AAOIFI SS 35 |
| Hawl | Wealth must be held for one **lunar** year (≈354 days) | Abu Dawud 1573 ("and a year passes on them") |
| Full loss resets | If the wealth drops to zero during the year, the hawl restarts | Consensus reported in al-Mawsu'a al-Fiqhiyya (dorar.net) |
| Personal-use assets are exempt | Home lived in, personal car, furniture, clothes | Bukhari 1464: "no zakat on a Muslim's horse or slave"; consensus |
| Trade goods are zakatable | Valued at market price on the zakat date | Majority; see §3 for the Maliki nuance and §2.9 for intent |
| Growth follows the original hawl | Profit on trade goods joins the hawl of the capital | Agreed (fiqh.islamonline.net, al-mal al-mustafad) |

When a Gregorian (solar) year is used instead of a lunar year, AAOIFI SS 35 sets
the rate at **2.577%** to compensate for the 11 extra days.

## 2. Questions where the schools differ

### 2.1 Which nisab applies to cash (paper money)?

Paper money did not exist when the schools were formed, so jurists measure it
against gold or silver.

| View | Who | Effect |
|---|---|---|
| Lower of the two nisabs (*al-anfa' lil-fuqara*, best for the poor) | Hanafi rule for trade goods, applied by analogy to cash; Muslim World League Fiqh Council (Makkah) resolution: zakat is due when cash reaches "the lower of the two nisabs" | Today this is almost always **silver** (595 g), so more people owe zakat |
| Gold nisab | AAOIFI SS 35 treats gold's nisab as the one recognised for trade goods; many modern zakat calculators | Higher threshold (85 g gold) |

**Decision input:** let the user pick gold or silver; default per school
(Hanafi/Hanbali → lower of the two, Maliki/Shafi'i → user choice, AAOIFI → gold).

### 2.2 Must the nisab last the whole year?

This determines how daily balance history is used.

| School | Rule |
|---|---|
| **Hanafi** (Abu Hanifa and his two companions) | Nisab is required only at the **start and end** of the hawl. A dip below nisab in the middle does not break the year, unless the wealth is lost entirely. (al-Kasani, *Bada'i' al-Sana'i'* 2/51) |
| **Maliki, Shafi'i, Hanbali** (and Zufar of the Hanafis) | Nisab must exist **throughout** the hawl. If wealth falls below nisab at any point, the hawl restarts from when it reaches nisab again. |

Sure stores a balance for every account for every day, so both rules can be
computed exactly from history.

### 2.3 New wealth acquired during the year (*al-mal al-mustafad*)

| School | Rule |
|---|---|
| **Hanafi** | New wealth of the same kind joins the existing nisab and is zakated on the **same hawl date**, even if received one day before it. |
| **Shafi'i, Hanbali** | New wealth that is not growth of existing wealth (salary, gift, inheritance) has its **own hawl** starting the day it is received. |
| **Maliki** | Profit follows the capital; other new cash has its own hawl. |
| All | Growth of existing wealth (trade profit) follows the original hawl. |

Per-deposit hawls (Shafi'i/Hanbali) would need FIFO lots over every deposit. Most
contemporary bodies instead let the payer pay on everything at the hawl date. This
counts as **advance payment** (*ta'jil al-zakat*), which the Hanafi, Shafi'i and
Hanbali schools allow. The Maliki school does not allow paying long before
the hawl, so this simplification is less exact for Maliki users (see limits).

### 2.4 Combining gold, silver and cash to reach nisab

| School | Rule |
|---|---|
| Hanafi, Maliki, and the main Hanbali view | Combine them by value to reach nisab |
| Shafi'i | Gold and silver are **not** combined (separate genera), but cash and trade goods are combined with either |
| Contemporary (Fiqh Academy, Saudi Council of Senior Scholars) | Paper money and trade goods are combined with gold or silver |

Sources: islamqa.info answers 144734 and 220039; Ibn Baz fatwa 1079. Ibn Qudama's
*al-Kafi* reports a Hanbali view against combining gold and silver, so the
Hanbali position is not uniform.

### 2.5 Debts the user owes

This is the most important difference for Sure, because Sure tracks credit cards,
loans and mortgages.

| School | Rule |
|---|---|
| **Hanafi** | Debts owed to people (*dayn al-'ibad*, any debt someone can demand) are deducted from zakatable wealth before checking nisab. Debts owed to God with no human claimant (vows, expiations) are not. |
| **Hanbali** | Debt that consumes the nisab or reduces it below nisab prevents zakat, for hidden wealth (cash, trade goods) and also for visible wealth. Pay the debt first, then zakat the rest. |
| **Maliki** | Debt is deducted from cash/gold/silver (*'ayn*), but **first offset against non-zakatable assets** the person could sell (e.g. a second car, extra property). Only the part of the debt those assets cannot cover reduces zakatable wealth. |
| **Shafi'i** (new and preferred view) | Debt does **not** prevent zakat. Zakat is due on gross zakatable wealth. |

Source: Egyptian Dar al-Ifta fatwa 15928, "The schools on deducting debt in zakat";
al-Mawsu'a al-Fiqhiyya; alukah.net on the conditions of debt that prevents zakat.

**Long-term debts (mortgages, student loans, car loans).** Classical rules predate
30-year mortgages. Contemporary practice (National Zakat Foundation UK,
Kuwait Zakat House seminars, AMJA) is to deduct only the **instalments due within
the next 12 months**, not the whole outstanding balance, and never the interest
part. Some Hanafi scholars allow only the payment currently due.

### 2.6 Gold and silver jewellery for personal use

| School | Rule |
|---|---|
| **Hanafi** | Zakatable, like bullion: the metal is the same whether worn or not. |
| **Maliki, Shafi'i, Hanbali** | **Not** zakatable if it is permitted jewellery worn for adornment. Zakatable if kept for saving/investment, or if it is jewellery men are forbidden to wear. |

Sources: binbaz.org.sa fatwas 5579 and 14157. Ibn Baz favoured paying it as a
precaution.

### 2.7 Wealth owned by a minor

| School | Rule |
|---|---|
| **Hanafi** | No zakat on the wealth of a child (or of an insane person), because zakat is an act of worship and they are not legally responsible. The hadith "the pen is lifted from three" (Abu Dawud, *Kitab al-Hudud*) is the main basis. |
| **Maliki, Shafi'i, Hanbali** | Zakat is due on a child's wealth; the guardian pays it from that wealth. The schools cite the reports from 'Umar and 'A'isha on paying zakat from orphans' wealth. |

Sure has accounts held for a child (US `ugma`, `utma`; Indian `ssy`). The feature
treats them as exempt for Hanafis and zakatable for the other schools.

### 2.8 Paying zakat early (*ta'jil al-zakat*)

| School | Rule |
|---|---|
| **Hanafi** | Allowed once the nisab is owned, even for several years ahead. |
| **Shafi'i** | Allowed once the nisab is owned, for one year ahead. |
| **Hanbali** | Allowed once the nisab is owned; the main view allows up to two years. |
| **Maliki** | Not allowed before the hawl, except a short time before it (about a month, per *Mukhtasar Khalil*). Zakat paid well before the hawl does not count. |

Basis: the Prophet allowed his uncle al-'Abbas to pay his zakat before it was
due (Abu Dawud and al-Tirmidhi, *Kitab al-Zakat*). This matters twice in the
feature: when the hawl is not complete yet, and when money gained during the
year has its own hawl (§2.3). In both cases three schools let the user pay now.

### 2.9 Intent for trade goods (*niyyat al-tijara*)

Goods become zakatable trade goods (*'urud al-tijara*) only through intent.

| Question | Rule |
|---|---|
| What makes an item trade goods? | The majority (Hanafi, Maliki, Shafi'i and the main Hanbali view) require two things: the intent to trade, and acquiring the item by exchange (buying it), with the intent present at acquisition. |
| Item bought for personal use, later meant for sale | The majority: intent alone does not turn it into trade goods; it becomes zakatable once it is actually sold or traded. A Hanbali narration, chosen by some later scholars, holds that intent alone is enough. |
| Item inherited or received as a gift | Not trade goods by acquisition for most schools, since it was not acquired by exchange; once sold, its proceeds are cash. |
| Item held to profit from its rise in value (investment) | Treated as trade goods by the majority: zakat on market value every year (Maliki *muhtakir*: once on sale, §3). |

Basis: the report of Samura ibn Jundub that the Prophet ordered zakat on "what
we prepare for sale" (Abu Dawud, *Kitab al-Zakat*), and the practice of 'Umar
in levying zakat on traders' goods.

Because intent cannot be read from a balance, the feature asks the owner what
each property, vehicle and other asset is held for (§5.3).

### 2.10 When debts consume all zakatable wealth

The Hanafi school breaks the hawl only if the nisab is lost completely (§2.2).
It also treats wealth fully taken up by debts that people can demand as if it
were not owned for zakat purposes (*mal mashghul bil-dayn*). The feature
therefore treats a day on which deductible debts equal or exceed zakatable
assets as a full loss that restarts a Hanafi hawl. This is the project's
reading of the two rules together, not a ruling quoted from a single text.

## 3. Contemporary rulings for modern assets

| Asset | Ruling | Source |
|---|---|---|
| Bank balances (checking, savings, CDs, money market) | Zakatable cash. Interest earned is not counted as the owner's wealth and must be given away (purified), not zakated. | AAOIFI SS 35; consensus on riba |
| Shares held **for trading** (short-term) | Zakat on full **market value** at 2.5%, like trade goods | IIFA resolution 28 (3/4), 1988; AAOIFI SS 35 |
| Shares held **long-term for dividends** | Zakat on the shareholder's portion of the company's zakatable assets (cash, receivables, inventory). If unknown, an estimate is allowed (AAOIFI SS 35 art. 4/2/4). If the company has no zakatable assets, zakat on the dividends only (IIFA, 13th session, 2001). Common practice: ≈25–30% of market value. | IIFA 28 (3/4); IIFA 13th session; AAOIFI SS 35 |
| Mutual funds / ETFs | Same as shares, depending on intent (trading vs holding) | AAOIFI SS 35 |
| Retirement accounts (401k, IRA, pensions) | Two views. (a) AMJA: zakat yearly on the **accessible** amount: balance − early-withdrawal penalty − tax. (b) Zakat Foundation of America and others: no zakat until accessible or withdrawn. | AMJA fatwas 21964 and 23284; zakat.org |
| Cryptocurrency | Where its use is accepted, treated as currency or trade goods: 2.5% of market value. Some bodies (e.g. Egyptian Dar al-Ifta) consider crypto impermissible; that is a separate question from zakat. Stablecoins are treated as cash. | SeekersGuidance; IslamQA; academic survey (Emerald, IMEFM 2021) |
| Rental property | No zakat on the property's value. Rent received is added to cash and zakated if it remains at the hawl date. | IIFA resolution, 2nd session (1985); Dar al-Ifta 16268; binbaz.org.sa 12968 |
| Property bought to resell (trade) | Zakat on market value every year | Majority; Dar al-Ifta 16268 |
| Land held without intent to trade | Not zakatable | Majority |
| Money owed **to** the user (receivables) | Strong (collectable) debt: Hanafi and Hanbali pay for past years once received; Shafi'i pay yearly; Maliki pay one year on receipt. | al-Mawsu'a al-Fiqhiyya; fiqh.islamonline.net |
| Money owed to the user that may not come back (*dayn da'if*, denied or owed by someone unable to pay) | Nothing is due while it is unpaid. Once repaid: Hanafis start a new hawl, Malikis pay for one year, Shafi'is and Hanbalis pay for every year it was owed. | al-Mawsu'a al-Fiqhiyya (*dayn*); Ibn Qudama, al-Mughni (*zakat al-dayn*) |
| Zakat from past years left unpaid | A debt owed to the poor. Schools that deduct debts deduct it from this year's wealth; Shafi'is do not. The unpaid zakat itself stays owed. | al-Mawsu'a al-Fiqhiyya (*zakat*, *dayn*); Ibn Qudama, al-Mughni |
| Jointly owned accounts | Zakat is on each owner's own share; each pays if their share (with their other wealth) reaches the nisab. | Majority; the Shafi'i *khulta* rule on mixed livestock does not extend to cash for most scholars |
| Overdrawn bank account (negative balance) | Not wealth: the overdraft is money owed to the bank, so it is a debt, deducted where the school deducts debts. | Follows from §2.5 |
| Interest-bearing savings | The principal is zakatable cash; the interest is not the owner's to keep and is given away in full, separately from zakat. | AAOIFI SS 35 |

### Maliki nuance for trade goods and shares

The Maliki school distinguishes the active trader (*mudir*), who values stock and
pays every year, from the long-term speculator (*muhtakir*), who pays **once, for
one year, when the asset is sold** for cash. Dar al-Ifta fatwa 17585 states this as
the preferred Maliki view for shares bought for profit. The other three schools
require yearly zakat on market value.

## 4. Mapping to Sure account types

Sure models accounts with `accountable_type` and a `subtype` (see
`app/models/*.rb` SUBTYPES). The table gives the default treatment the feature
should apply, which users can override per account.

| Sure account (type / subtype) | Default treatment | Notes per school |
|---|---|---|
| **Depository**: cash, checking, savings, cd, money_market | Zakatable at 100% of balance | Same in all schools. Interest income should be excluded and flagged for purification. |
| **Depository**: hsa | Zakatable (accessible cash) | Treat like retirement if the user says it is restricted |
| **Investment**: ugma, utma (and Depository/Investment `ssy`) | Exempt for Hanafis, zakatable for the other schools | Wealth owned by a minor (§2.7) |
| **Investment**: brokerage, cash_management, mutual_fund, isa, tfsa, pea, indian_* | Zakatable. Default **trading → 100% market value**. Option: **long-term → zakatable-asset ratio** (default 30%, user-editable) | Maliki *muhtakir*: pay on sale only (not modelled, see limits) |
| **Investment**: 401k, 403b, 457b, tsp, ira, roth_*, sep_ira, simple_ira, pension, retirement, sipp, rrsp, super, 529_plan, … (tax_deferred / tax_advantaged) | **Configurable**: (a) accessible amount = balance × (1 − penalty − tax rate), default; (b) exempt until withdrawn | Contemporary question, not a school difference |
| **Investment**: gold, gold_etf, gold_mf, sgb | Zakatable as gold, 100% of value | Shafi'i: not combined with silver for nisab |
| **Investment**: angel, trust, other | User decides (included at 100% by default with a warning) | |
| **Crypto**: wallet, exchange | Zakatable, 100% of market value | Note the permissibility debate |
| **Property**: single_family_home, condominium, apartment, townhouse, second_home | **Exempt** (personal use) | Consensus |
| **Property**: investment_property, multi_family_home, commercial | **Exempt value, rent counted as cash** | If the user marks it "for sale" or "investment" → zakatable at market value (§2.9) |
| **Property**: plot, agri_land | Exempt unless marked "for sale" or "investment" | Crops (*'ushr*) are out of scope |
| **Vehicle** | Exempt (personal use) | Zakatable if marked "for sale" or "investment" |
| **OtherAsset** | Left for review until the user states the intent: personal use, for sale, investment, jewellery worn, jewellery kept as savings, money owed to me, money owed that may not come back | Jewellery worn: Hanafi → zakatable, others → exempt. Kept as savings: zakatable for all (§2.6). Money owed: zakatable yearly; doubtful: nothing until repaid (§3) |
| Any account with a **negative balance** | Debt (an overdraft is money owed to the bank) | Deducted where the school deducts debts |
| **CreditCard** | Liability: full balance deductible (due now) | Shafi'i: not deducted |
| **Loan**: mortgage, student, auto, home_equity, business, other | Liability: deduct **next 12 months of principal** (user enters monthly payment; default 0) | Hanafi/Hanbali/Maliki deduct; Shafi'i does not; Maliki first offsets against exempt assets |
| **Loan**: line_of_credit | Liability: balance due now is deductible | |
| **OtherLiability** | Deductible if due within 12 months (user flag) | |

## 5. How the Zakat page applies these rulings

### 5.1 The calculation (`Zakat::Assessment`)

1. Every visible account included in reports gets a treatment from its type,
   subtype, the chosen school and any stated intent: *zakatable*, *exempt*,
   *deductible* (a debt the school deducts), *not deducted* (a debt under
   Shafi'i), *not yet* (retirement money the user counts only once
   withdrawn), *when repaid* (money owed that may not come back) or *needs
   review*. An asset with a negative balance, such as an overdrawn account, is
   treated as a debt.
2. Only the user's share of each account is counted (100, 75, 50, 25 or 0%),
   because zakat is owed by each person on their own wealth while Sure shows
   the household. The share applies to balances and debts alike.
3. Balances in other currencies are converted to the family currency at today's
   rate; an account with no rate is left out rather than counted at 1:1.
4. Zakatable wealth = the sum of zakatable accounts. Two options count part of
   an investment account's value: retirement accounts at the 70% that could be
   withdrawn today after penalty and tax (AMJA), and long-term shares at 30%,
   AAOIFI's estimate of a company's zakatable assets (§3). Retirement accounts
   can also be counted in full or left out until withdrawn.
5. Deductions follow §2.5: in full for Hanafi and Hanbali, after setting debts
   against exempt assets for Maliki, none for Shafi'i. Zakat left unpaid from
   past years, if the user enters it, is deducted the same way (§3).
6. Net wealth is compared with the nisab the user picks (gold 85 g or silver
   595 g). Prices per gram start at today's market price from Yahoo Finance,
   which Sure already uses (gold and silver futures, converted from troy
   ounces and to the family currency), and the user can change them. If Yahoo
   is unavailable the last known price is reused with its date, or a
   placeholder is shown with a note. At or above the nisab, zakat due = 2.5%.
7. The page breaks the result down by account type and shows how much of the
   zakat each type contributes. Debts lower every type's share in proportion,
   so the shares add up to the zakat due.
8. The user may give more than the obligation, up to the net wealth left after
   zakat. The extra is shown apart, as voluntary charity (*sadaqa*).

### 5.2 The hawl (`Zakat::Hawl`)

The hawl is checked against Sure's daily balance history for the last 354 days.

1. Each day's net wealth is computed with the same treatments, shares and debt
   rules as §5.1, so the last day matches the page's net wealth exactly. An
   account that was overdrawn on a given day counts as a debt that day.
2. A day **breaks** the hawl when net wealth is below the nisab (Maliki,
   Shafi'i, Hanbali) or reaches zero (Hanafi, §2.2 and §2.10). The next day at
   or above the nisab starts a new hawl.
3. The result is one of four statuses:

| Status | Meaning |
|---|---|
| Complete | The nisab was held for the whole lunar year: zakat is due now. |
| Not complete yet | The hawl began during the year; the page gives the start date, the completion date and the days left, and says whether the school allows paying early (§2.8). |
| Can't be checked | Sure's history is shorter than a lunar year and shows no break, so the hawl cannot be confirmed either way. |
| Not running | Net wealth is below the nisab today. |

4. For a Hanafi hawl that is complete, the page also reports a day the wealth
   dipped below the nisab, since that does not break a Hanafi hawl.
5. For the other schools, the page splits net wealth into the part **held all
   year** (the year's lowest net wealth) and the part **gained during the year**,
   which has its own hawl (§2.3), and gives the zakat on the first part.
6. Missing history is handled openly rather than guessed:
   - an account with no history at all counts at today's balance for every day;
   - an account whose history starts during the year counts cash and debts as
     zero before its first balance (they began then), and exempt assets such as
     a home at their first known value (they existed, Sure had no record);
   - both cases are listed on the page.

### 5.3 Intent per asset

A card lists every property, vehicle and other asset with a choice of intent:
personal use, for sale, investment, and for other assets jewellery worn,
jewellery kept as savings, money owed to me, or money owed that may not come
back (§2.6, §2.9, §3). Personal use is exempt; for sale and investment are
zakatable at the account's value; jewellery follows §2.6 for the chosen
school; money owed is zakatable, and doubtful money owed is not counted until
repaid. Other assets with no stated intent stay "needs review" and are not
counted, so the app never decides a disputed ruling for the user.

A second card, collapsed by default, sets the user's share of each account.

### 5.4 Ask AI

A small assistant answers questions about the page. Each request carries the
page's figures (school, nisab, zakatable wealth, debts, net wealth, zakat due)
and the hawl status with its exact dates, and tells the model not to recompute
them. This keeps answers tied to the user's real numbers. Answers end with a
reminder that the AI can be wrong and that complex cases need a scholar.

## 6. Implementation status

| Ruling | Status | Notes |
|---|---|---|
| Rate, nisab by gold or silver (§1, §2.1) | Done | User picks the basis; prices start at today's market price and can be changed |
| Debt deduction per school (§2.5) | Done | Full balance of each debt |
| Overdrawn accounts as debts (§3) | Done | Also day by day in the hawl |
| User's share of each account (§3) | Done | 100, 75, 50, 25 or 0%, for balances, debts and the hawl |
| Next 12 months of long-term loans (§2.5) | In progress | Option to deduct only a year of instalments |
| Hawl per school, from daily history (§2.2, §2.10) | Done | Today's nisab and exchange rates are used for past days |
| Money gained during the year (§2.3) | Done | Split shown for Maliki, Shafi'i, Hanbali |
| Paying early (§2.8) | Done | Shown on the page and given to the assistant |
| Minors' accounts (§2.7) | Done | Exempt for Hanafis |
| Jewellery and trade goods by intent (§2.6, §2.9) | Done | Intent chosen per account on the page |
| Money owed to the user, collectable or doubtful (§3) | Done | Intents on other assets |
| Unpaid zakat from past years (§3) | Done | Entered in the settings; deducted except by Shafi'is |
| Rental property (§3) | Done | Value exempt; rent is already in cash accounts |
| Retirement accounts (§3) | Done | Full value, 70% accessible, or not until withdrawn |
| Long-term shares at a zakatable-asset ratio (§3) | Done | Market value or 30% |
| Combining gold and silver for nisab (§2.4) | Not needed yet | Sure holds no physical gold or silver balances apart from gold investment subtypes |
| Maliki *muhtakir*, interest purification | Not yet | See §9 |
| Solar-year rate of 2.577% | Not yet | Lunar year only |

## 7. Worked example on Sure's demo data

The demo family's accounts give zakatable wealth of $515,493.52 (cash, investments
and crypto) and debts of $445,648.60, mostly a $320,000 mortgage. The debts
include the Marcus savings account, which is overdrawn by $64,917 and so counts
as a debt (§3). The home ($350,000) and two cars ($22,500) are exempt. With gold
at $100/g the nisab is $8,500; with the live price the nisab follows the market.
All accounts are counted as wholly the user's.

| School | Debts deducted | Net wealth | Zakat due | Hawl on the demo history |
|---|---|---|---|---|
| Hanafi | $445,648.60 | $69,844.92 | $1,746.12 | Not complete: debts covered all zakatable wealth on 16 Jul 2026, so the hawl restarted on 31 Jul 2026 and completes on 20 Jul 2027 |
| Maliki | $73,148.60 | $442,344.92 | $11,058.62 | Complete; $256,077.81 held all year, zakat on it $6,401.95 |
| Shafi'i | $0 | $515,493.52 | $12,887.34 | Complete; $318,475.23 held all year, zakat on it $7,961.88 |
| Hanbali | $445,648.60 | $69,844.92 | $1,746.12 | Not complete: net wealth fell below the nisab on 30 Jul 2026, so the hawl restarted on 31 Jul 2026 and completes on 20 Jul 2027 |

The Maliki deduction is smaller because the $445,648.60 of debts is first set
against the $372,500 of exempt home and cars, leaving $73,148.60. Choosing
"jewellery worn" for the $2,000 jewellery adds it to Hanafi wealth only;
choosing "for sale" for the home adds $350,000 to zakatable wealth in every
school. The demo history is generated data, so the hawl dates illustrate the
rules rather than a real household.

## 8. Presets by school

Each school is a preset of rule switches. Today the page applies the school's
preset as a whole; letting users change individual switches is planned. The
page shows which rules applied.

| Switch | Hanafi | Maliki | Shafi'i | Hanbali | AAOIFI (contemporary) |
|---|---|---|---|---|---|
| Nisab basis | Lower of gold/silver | Gold or silver (user) | Gold or silver (user) | Lower of gold/silver | Gold |
| Nisab must hold all year | No (start + end) | Yes | Yes | Yes | Yes |
| Combine gold and silver for nisab | Yes | Yes | No | Yes | Yes |
| Deduct debts | Yes (due debts) | Yes, after offsetting exempt assets | No | Yes | Yes (current portion) |
| Personal jewellery zakatable | Yes | No | No | No | No (unless for saving) |
| New wealth during year | Joins hawl | Own hawl (profit follows capital) | Own hawl | Own hawl | Pay on all at hawl date |
| Paying early | Allowed | Only shortly before the hawl | Allowed (one year) | Allowed (up to two years) | Allowed |
| Minors' wealth | Exempt | Zakatable | Zakatable | Zakatable | Zakatable |
| Hawl broken by | Total loss | Any day below nisab | Any day below nisab | Any day below nisab | Any day below nisab |
| Year basis | Lunar (2.5%) | Lunar | Lunar | Lunar | Lunar 2.5% or solar 2.577% |

## 9. Assumptions and known limits

- **Zakat is owed by individuals, but Sure groups accounts by family.** The user
  sets their share of each account; the share is not saved and starts at 100%.
- **Gold and silver prices** come from futures prices, which usually sit within
  about 1% of spot. Yahoo limits how often it is asked, so a price may be up to
  six hours old, or older with its date shown when Yahoo is unavailable.
- **Past days use today's prices.** The hawl check values every past day at
  today's nisab and exchange rates, not the prices of that day.
- **Per-deposit hawls** (Shafi'i/Hanbali/Maliki *mal mustafad*) are approximated
  by the year's lowest net wealth: what was held all year has completed the hawl,
  the rest has not. Exact per-deposit dates would need every deposit tracked as
  its own lot. Paying on the rest early is allowed by three schools (§2.8).
- **The lunar year is 354 days.** A Hijri year is 354 or 355 days; the hawl date
  can be off by a day.
- **Gaps in history** are flagged rather than filled: accounts with no history,
  or history that starts during the year, are listed on the page (§5.2).
- **Settings are not saved.** Intents, shares and options live in the page's
  link and reset when the page is opened afresh.
- **The 70% accessible share** of retirement accounts assumes a 10% penalty and
  about 20% tax; the real figure depends on the user's tax position.
- **Doubtful money owed** is left out until repaid; the page does not track it
  to work out the zakat due on repayment.
- **The AI assistant** is given the page's figures, not the options behind them.
- **The default nisab is gold for every school.** §2.1 suggests the lower of the
  two for Hanafi and Hanbali users; the user can switch to silver.
- **Maliki *muhtakir*** (pay once on sale) is not modelled.
- **Company-level zakatable-asset ratios** for shares are a single 30% estimate,
  not per-security financial data, and apply to every non-retirement
  investment account when chosen.
- **Interest purification** is shown as a separate amount when transactions are
  categorised as interest income. It is not zakat.
- **Livestock, crops, minerals and zakat al-fitr** are not supported.
- This is a calculator, not a fatwa. The UI tells users to confirm with a scholar
  they trust for complex cases.

## 10. Glossary

| Term | Meaning |
|---|---|
| *Zakat al-mal* | The yearly obligatory alms on wealth, 2.5% of what is zakatable |
| *Nisab* | The minimum wealth on which zakat is due: 85 g of gold or 595 g of silver |
| *Hawl* | The lunar year the nisab must be held before zakat is due |
| *Madhhab* | A school of Islamic law: Hanafi, Maliki, Shafi'i, Hanbali |
| *Al-mal al-mustafad* | Wealth gained during the year (salary, gift, inheritance) |
| *Ta'jil al-zakat* | Paying zakat before it is due |
| *'Urud al-tijara* | Trade goods: items acquired with the intent to sell for profit |
| *Niyya* | Intent, which decides whether an item is for personal use or trade |
| *Dayn* | A debt; *dayn al-'ibad* is a debt owed to people |
| *Mal mashghul bil-dayn* | Wealth fully taken up by debt, treated as not owned for zakat by Hanafis |
| *Mudir* / *muhtakir* | Maliki terms for the active trader and the long-term holder awaiting a price rise |
| *Hulli* | Jewellery |
| *Sadaqa* | Voluntary charity beyond the obligation |
| *AAOIFI* | Accounting and Auditing Organization for Islamic Financial Institutions |
| *IIFA* | International Islamic Fiqh Academy (of the Organisation of Islamic Cooperation) |

## 11. Sources

Primary texts
- Abu Dawud, *Sunan*, hadith 1573 (nisab and hawl): <https://sunnah.com/abudawud:1573>
- al-Bukhari, *Sahih*, hadith 1464 (no zakat on personal horse or slave): <https://sunnah.com/bukhari:1464>
- al-Kasani, *Bada'i' al-Sana'i'* 2/51 (Hanafi: nisab at both ends of the hawl)
- Ibn Qudama, *al-Mughni* and *al-Kafi* (Hanbali)
- al-Nawawi, *al-Majmu'* (Shafi'i)
- al-Dardir, *al-Sharh al-Kabir* on *Mukhtasar Khalil* (Maliki), including paying zakat shortly before the hawl
- Abu Dawud and al-Tirmidhi, *Kitab al-Zakat*: al-'Abbas paying his zakat early; Samura ibn Jundub on zakat on goods prepared for sale
- Abu Dawud, *Kitab al-Hudud*: "the pen is lifted from three" (Hanafi basis on minors' wealth)
- Ibn Qudama, *al-Mughni*, chapters on paying early, trade goods and orphans' wealth

Standards and academy resolutions
- AAOIFI Shari'ah Standard No. 35, Zakah: <https://cis.aaoifi.com/ru/?p=1727>. Analysis: <https://www.emerald.com/insight/content/doi/10.1108/JMLC-10-2020-0117/full/html>
- International Islamic Fiqh Academy, resolution 28 (3/4) on zakat on company shares: <https://iifa-aifi.org/en/32294.html>
- IIFA, zakat on shares held for income: <https://iifa-aifi.org/en/32840.html>
- IIFA resolution on rented real estate (2nd session, 1985), text reproduced at: <https://fiqh.islamonline.net/wp-content/uploads/pdf/fiqh-islamonline-net-3714.pdf>

Encyclopaedias and fatwa bodies
- al-Mawsu'a al-Fiqhiyya (dorar.net), nisab continuity: <https://dorar.net/feqhia/2180>; debt: <https://dorar.net/feqhia/2096>; paper-money nisab: <https://dorar.net/feqhia/2162>
- Egyptian Dar al-Ifta, schools on deducting debt (15928): <https://www.dar-alifta.org/ar/fatwa/details/15928>
- Egyptian Dar al-Ifta, rental income (16268): <https://www.dar-alifta.org/ar/fatwa/details/16268>
- Egyptian Dar al-Ifta, trade goods awaiting profit, Maliki *muhtakir* (17585): <https://www.dar-alifta.org/ar/fatwa/details/17585>
- Fiqh Islamonline, nisab broken during the hawl: <https://fiqh.islamonline.net/%D8%A7%D9%84%D9%86%D8%B5%D8%A7%D8%A8-%D8%A3%D8%AB%D9%86%D8%A7%D8%A1-%D8%A7%D9%84%D8%AD%D9%88%D9%84/>
- Fiqh Islamonline, *al-mal al-mustafad*: <https://fiqh.islamonline.net/%D9%83%D9%8A%D9%81-%D9%8A%D8%B2%D9%83%D9%89-%D8%A7%D9%84%D9%85%D8%A7%D9%84-%D8%A7%D9%84%D9%85%D8%B3%D8%AA%D9%81%D8%A7%D8%AF%D8%9F/>
- IslamQA, paper-money nisab by silver or gold (370380): <https://islamqa.info/ar/answers/370380>
- IslamQA, combining gold and silver (144734): <https://islamqa.info/ar/answers/144734>; paper money (220039): <https://islamqa.info/ar/answers/220039>
- Ibn Baz, jewellery (5579, 14157): <https://binbaz.org.sa/fatwas/5579>, <https://binbaz.org.sa/fatwas/14157>; rented property (12968): <https://binbaz.org.sa/fatwas/12968>
- alukah.net, conditions of debt that prevents zakat: <https://www.alukah.net/alaqeel/1/69778/>

Contemporary guidance on modern assets
- National Zakat Foundation (UK), deductible liabilities: <https://nzf.org.uk/knowledge/which-debts-can-be-deducted-from-my-zakat-calculation/>
- AMJA, zakat and the 401(k): <https://amjaonline.org/fatwa/en/23284/zakat-and-the-401k-retirement-plan>, <https://www.amjaonline.org/fatwa/en/21964/zakat-on-401k-or-retirement-plan>
- Zakat Foundation of America, 401(k)/IRA: <https://www.zakat.org/is-zakat-owed-on-401k-plans-and-individual-retirement-accounts-ira>; mortgages: <https://www.zakat.org/can-home-mortgages-be-deducted-from-zakat-as-debt>
- SeekersGuidance, zakat on cryptocurrencies: <https://seekersguidance.org/answers/zakat/is-zakat-payable-on-cryptocurrencies/>
- Zakat on crypto assets (academic): <https://emerald.com/insight/content/doi/10.1108/IMEFM-12-2021-0487>
