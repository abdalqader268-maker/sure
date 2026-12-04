# Zakat research: rulings by madhab, mapped to Sure accounts

This document records the fiqh research behind the Zakat feature. It compares the
four Sunni schools (Hanafi, Maliki, Shafi'i, Hanbali) and the main contemporary
bodies (AAOIFI, the International Islamic Fiqh Academy, national fatwa bodies) on
every question the feature has to answer, then maps each Sure account type to a
ruling. Product and implementation decisions built on this research live in
`docs/zakat/README.md`.

> Scope: zakat on wealth (zakat al-mal) held in money, gold/silver, trade goods,
> investments and crypto. Zakat al-fitr, livestock, crops and mined minerals are
> out of scope because Sure has no records for them.

## 1. Rules all four schools agree on

| Rule | Detail | Basis |
|---|---|---|
| Rate | 2.5% (one fortieth) of zakatable wealth | Abu Dawud 1573: five dirhams on two hundred |
| Nisab for gold | 20 mithqal ≈ **85 g** of gold | Abu Dawud 1573; AAOIFI SS 35 |
| Nisab for silver | 200 dirhams ≈ **595 g** of silver | Abu Dawud 1573; AAOIFI SS 35 |
| Hawl | Wealth must be held for one **lunar** year (≈354 days) | Abu Dawud 1573 ("and a year passes on them") |
| Full loss resets | If the wealth drops to zero during the year, the hawl restarts | Consensus reported in al-Mawsu'a al-Fiqhiyya (dorar.net) |
| Personal-use assets are exempt | Home lived in, personal car, furniture, clothes | Bukhari 1464: "no zakat on a Muslim's horse or slave"; consensus |
| Trade goods are zakatable | Valued at market price on the zakat date | Majority; see §4.6 for the Maliki nuance |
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
| **Investment**: brokerage, cash_management, mutual_fund, ugma/utma, isa, tfsa, pea, indian_* | Zakatable. Default **trading → 100% market value**. Option: **long-term → zakatable-asset ratio** (default 30%, user-editable) | Maliki *muhtakir*: pay on sale only (not modelled, see limits) |
| **Investment**: 401k, 403b, 457b, tsp, ira, roth_*, sep_ira, simple_ira, pension, retirement, sipp, rrsp, super, 529_plan, … (tax_deferred / tax_advantaged) | **Configurable**: (a) accessible amount = balance × (1 − penalty − tax rate), default; (b) exempt until withdrawn | Contemporary question, not a school difference |
| **Investment**: gold, gold_etf, gold_mf, sgb | Zakatable as gold, 100% of value | Shafi'i: not combined with silver for nisab |
| **Investment**: angel, trust, other | User decides (included at 100% by default with a warning) | |
| **Crypto**: wallet, exchange | Zakatable, 100% of market value | Note the permissibility debate |
| **Property**: single_family_home, condominium, apartment, townhouse, second_home | **Exempt** (personal use) | Consensus |
| **Property**: investment_property, multi_family_home, commercial | **Exempt value, rent counted as cash** | If the user marks it "held for sale" → zakatable at market value |
| **Property**: plot, agri_land | Exempt unless marked "held for sale" | Crops (*'ushr*) are out of scope |
| **Vehicle** | Exempt (personal use) | Zakatable only if marked as trade inventory |
| **OtherAsset** | User chooses a category: gold/silver jewellery, trade goods, receivable, personal use | Jewellery: Hanafi → zakatable; others → exempt unless held as savings |
| **CreditCard** | Liability: full balance deductible (due now) | Shafi'i: not deducted |
| **Loan**: mortgage, student, auto, home_equity, business, other | Liability: deduct **next 12 months of principal** (user enters monthly payment; default 0) | Hanafi/Hanbali/Maliki deduct; Shafi'i does not; Maliki first offsets against exempt assets |
| **Loan**: line_of_credit | Liability: balance due now is deductible | |
| **OtherLiability** | Deductible if due within 12 months (user flag) | |

## 5. Presets the feature will offer

Each school becomes a preset of rule switches. Users can start from a preset and
change individual switches. The calculation report shows which switches applied.

| Switch | Hanafi | Maliki | Shafi'i | Hanbali | AAOIFI (contemporary) |
|---|---|---|---|---|---|
| Nisab basis | Lower of gold/silver | Gold or silver (user) | Gold or silver (user) | Lower of gold/silver | Gold |
| Nisab must hold all year | No (start + end) | Yes | Yes | Yes | Yes |
| Combine gold and silver for nisab | Yes | Yes | No | Yes | Yes |
| Deduct debts | Yes (due debts) | Yes, after offsetting exempt assets | No | Yes | Yes (current portion) |
| Personal jewellery zakatable | Yes | No | No | No | No (unless for saving) |
| New wealth during year | Joins hawl | Own hawl (paid early) | Own hawl (paid early) | Own hawl (paid early) | Pay on all at hawl date |
| Year basis | Lunar (2.5%) | Lunar | Lunar | Lunar | Lunar 2.5% or solar 2.577% |

## 6. Assumptions and known limits

- **Zakat is owed by individuals, but Sure groups accounts by family.** The feature
  calculates per family by default. It can filter to accounts owned by one user,
  but it does not split jointly-owned accounts.
- **Gold and silver prices** are entered by the user (price per gram, per currency,
  with a date). Sure has no reliable bullion price feed for every currency.
- **Per-deposit hawls** (Shafi'i/Hanbali/Maliki *mal mustafad*) are approximated as
  advance payment on the hawl date. This is allowed by three schools but not
  by the Maliki school.
- **Maliki *muhtakir*** (pay once on sale) and **receivables** are not modelled.
- **Company-level zakatable-asset ratios** for shares are a single user-editable
  percentage, not per-security financial data.
- **Interest purification** is shown as a separate amount when transactions are
  categorised as interest income. It is not zakat.
- **Livestock, crops, minerals and zakat al-fitr** are not supported.
- This is a calculator, not a fatwa. The UI tells users to confirm with a scholar
  they trust for complex cases.

## 7. Sources

Primary texts
- Abu Dawud, *Sunan*, hadith 1573 (nisab and hawl): <https://sunnah.com/abudawud:1573>
- al-Bukhari, *Sahih*, hadith 1464 (no zakat on personal horse or slave): <https://sunnah.com/bukhari:1464>
- al-Kasani, *Bada'i' al-Sana'i'* 2/51 (Hanafi: nisab at both ends of the hawl)
- Ibn Qudama, *al-Mughni* and *al-Kafi* (Hanbali)
- al-Nawawi, *al-Majmu'* (Shafi'i)
- al-Dardir, *al-Sharh al-Kabir* on *Mukhtasar Khalil* (Maliki)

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
