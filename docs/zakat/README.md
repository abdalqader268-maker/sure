# Zakat in Sure: submission summary

**Team تشرين, An-Najah University. FTS Hackathon, 5 December 2026.**
Branch [`تشرين`](https://github.com/abdalqader268-maker/sure/tree/تشرين) on
[abdalqader268-maker/sure](https://github.com/abdalqader268-maker/sure).

A Zakat page inside Sure that works out a user's zakat from the accounts and
daily balance history Sure already holds, under the school of law
(madhab) the user follows, and explains every figure. One principle runs
through it: **the rules calculate, the AI explains, and the user decides.**

- Rulings, sources and limits: [research.md](research.md)
- Code: `app/models/zakat/`, `app/controllers/zakat_controller.rb`, `app/views/zakat/`
- Tests: `test/models/zakat/`

## What the page does

| Area | Behaviour |
|---|---|
| Calculation | Each visible account gets a treatment from its type, subtype, the school and the user's choices: zakatable, exempt, deductible debt, not deducted, not yet, when repaid, or needs review. Net wealth is compared with the nisab; at or above it, zakat is 2.5%. |
| Four schools | Hanafi, Maliki, Shafi'i, Hanbali. Debts follow each school: deducted in full (Hanafi, Hanbali), set against exempt assets first (Maliki), not deducted (Shafi'i). Hanafis exempt minors' accounts. |
| Nisab | 85 g of gold or 595 g of silver. Prices start at today's market price from Yahoo Finance, the provider Sure already uses, converted from troy ounces to grams and to the family currency. The user can change them. |
| Hawl | Checked from Sure's daily balances for the last 354 days, with each school's rule for what breaks it and for money gained during the year. Shows the start date, the completion date and the days left, and whether paying early is allowed. |
| Intent per asset | Property, vehicles and other assets: personal use, for sale, investment, jewellery worn, jewellery kept as savings, money owed to me, money owed that may not come back. |
| Special cases | Overdrawn accounts count as debts. Retirement accounts at full value, at the 70% withdrawable today, or not until withdrawn. Long-term shares at market value or at 30% (AAOIFI). Unpaid zakat from past years. The user's share of each account, since zakat is owed per person while Sure shows the household. |
| Breakdown | Totals, counted value and share of the zakat for each account type, then each account with its treatment. |
| Extra charity | Optional amount on top of the obligation, capped at the net wealth left. |
| Ask AI | Answers questions with the page's figures and hawl dates attached, and is told not to recompute them. |

## Product decisions

1. **The app never decides a disputed ruling for the user.** Where scholars
   differ (worn jewellery, retirement accounts, long-term shares), the page
   offers the recognised views with their sources and the user picks. Assets
   whose ruling depends on intent stay "needs review" until the user states it.
2. **The AI explains; it does not calculate or give fatwas.** It receives the
   page's figures and dates, so it cannot contradict them, and every answer
   tells the user to confirm complex cases with a scholar.
3. **No machine learning in the calculation.** Zakat is a fixed set of rules
   that must be exact and explainable. Machine learning fits suggestions the
   user confirms, such as proposing an intent for each asset (next steps).
4. **Build on what Sure already has.** Accounts, daily balances, exchange
   rates, the Yahoo Finance provider, the LLM provider and Sure's design system
   components. No new dependency and no migration.
5. **Show the working.** Each figure has a line explaining where it comes
   from, and the limits are written down rather than hidden.

## Stays correct after edits and imports

Nothing is stored: the page recalculates from current balances and the daily
`Balance` history on every visit. When a user edits a transaction or imports
past records, Sure's sync recalculates the balances, and the next visit to the
Zakat page reflects them, including the hawl.

## Validation

- **53 model tests** for the calculation, the hawl, intents, options, shares,
  special debts and metal prices (`bin/rails test test/models/zakat`).
- **Full suite green:** 20,328 tests, 0 failures. Brakeman: 0 warnings.
  Rubocop and erb_lint clean on the changed files.
- **Published worked examples**, run through the calculation with the same
  rules each source applies:

| Source | Their answer | Result |
|---|---|---|
| Muslim Hands (UK) | 162.50 | Matches with the silver nisab |
| Islamic Relief Australia, "Sara" | 760 | Matches under Hanafi (jewellery worn counted) |
| calculate.co.nz | 500 | Matches under Hanafi, Maliki and Hanbali |
| National Zakat Foundation (UK) | 0 or 250 | Matches both variants |
| Zakat Foundation of America, "Zaid" | 200 | Matches when only the payment due now is entered as the debt |

The one gap is the last example: Sure stores a mortgage's full balance, while
that source deducts only the payment due. Deducting the next 12 months of
instalments is the planned fix.

## Trying it

In a Codespace or a local Sure setup:

```sh
bin/setup
bin/rails demo_data:default
bin/dev
```

Sign in as `user@example.com` and open **Zakat** in the sidebar (desktop
layout), or go to `/zakat`. Ask AI needs an LLM provider configured in Sure's
settings and AI enabled for the user.

## Limits

- Settings (school, intents, shares, options) live in the page's link and are
  not saved.
- Long-term loans deduct their full balance; deducting 12 months of
  instalments is in progress.
- The hawl values past days at today's nisab and exchange rates, and
  approximates per-deposit hawls by the year's lowest net wealth.
- Paying for the whole family: zakat and the nisab are per person, so this
  needs each member's accounts assessed separately (next steps).
- The interface is in English only.

The full list, with reasons, is in [research.md §9](research.md#9-assumptions-and-known-limits).

## Next steps

1. Save each user's settings.
2. Deduct the next 12 months of long-term loan instalments.
3. Family payment: assess each member's own accounts by Sure's account owner
   against the nisab, and total what the payer gives on their behalf.
4. Let the AI suggest an intent for each asset from its name and
   transactions, for the user to confirm.
5. Measure use: page visits, schools and intents changed, questions asked.
