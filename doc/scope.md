# takspaks — Supported Scope Matrix (2025)

`takspaks` targets an honest, explicit beachhead. Regimes outside the supported
table below are not silently approximated: if a return requires an unsupported
form or credit, do not rely on output without adding the corresponding rules
and reconciled fixtures first.

## 1. Tax Year 2025 Coverage

| Pack | Area | Status | Notes |
|---|---|---|---|
| `us_fed-2025` | **Filing statuses** | Supported | Single, MFJ, MFS (incl. spouse-itemizes `$0` standard deduction), HOH, QSS |
| `us_fed-2025` | **Federal Form 1040 (core)** | Supported | W-2 wages, 1099-INT, 1099-DIV, 1099-B/Schedule D, standard deduction (incl. 65+/blind), IRS Tax Table midpoints vs. brackets, QDCG worksheet, direct Foreign Tax Credit (line 20), NIIT (line 23), estimated payments, withholding, refund/balance due; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule A** | Supported | Medical expenses (>7.5% AGI floor), 2025 P.L. 119-21 SALT cap (`$40,000` / `$20,000` MFS phasing down at 30% above `$500k`/`$250k` `magi_salt` to `$10k`/`$5k`, income vs. sales tax election), mortgage interest, charitable gifts (60% AGI cap), claim-of-right repayments, auto standard vs. itemized selection (incl. MFS forced itemized and Line 18 election); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule B** | Supported | Interest & ordinary dividend payer tables (`f1099_int`, `f1099_div`), `$1,500` filing threshold, and Part III foreign account/trust checkboxes (lines 7a/7b/8); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule C** | Supported | Sole proprietorship profit or loss from `f1099_nec` + `business` record (Part I gross receipts/COGS, Part II itemized expenses, line 30 home office capped at tentative profit per IRC §280A(c)(5), line 32a at-risk check on loss) -> Schedule 1 line 3; single sole proprietorship per return; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule D** | Supported | Short-term & long-term netting from Form 8949 (lines `1b`, `2`, `8b`, `9`), prior-year carryovers (from `prior_year` facts), `-$3,000` (`-$1,500` MFS) loss cap; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule SE** | Supported | Self-employment tax on Schedule C net profit (`92.35%` factor, `$400` threshold, 2025 `$176,100` OASDI wage base reduced by taxpayer W-2 Box 3 wages, `12.4%` OASDI + `2.9%` Medicare -> Schedule 2 line 4, `50%` deductible half -> Schedule 1 line 15); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Form 8949** | Supported | Boxes A & B (short-term basis reported / not reported), Boxes D & E (long-term basis reported / not reported), adjustment code `(f)` & amount `(g)` (e.g. wash-sale code `W`), automatic multi-page overflow and category page cloning; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule 1** | Supported | Structural hub: Part I taxable state tax refund (line 1), Schedule C business profit/loss (line 3), 1099-G unemployment compensation (line 7), and taxable HSA distributions (line 8f -> 1040 line 8); Part II educator expenses (line 11, `$300`/educator), HSA deduction (line 13), deductible half of SE tax (line 15), 1099-INT early withdrawal penalty (line 18), and 1098-E student loan interest deduction (line 21, IRC §221 with dedicated `magi_student_loan` phaseout -> 1040 line 10); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule 8812 (CTC / ODC / ACTC)** | Supported | 2025 P.L. 119-21 `$2,200` per qualifying child under 17 with SSN, `$500` ODC per other dependent, `$400k` MFJ / `$200k` phaseout (`$50` per `$1,000` rounded up, dedicated `magi_ctc`), Credit Limit Worksheet A -> Form 1040 line 19, refundable ACTC Parts II-A & II-B (`$1,700`/child cap, 15% over `$2,500` earned income incl. net SE earnings, 3+ children payroll-tax method incl. line 22 SE deduction -> Form 1040 line 28), Form 1040 Page 1 dependents table (up to 4); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Form 8889 (HSA)** | Supported | Self-only (`$4,300`) and family (`$8,550`) HDHP limits (Rev. Proc. 2024-25), month proration, age-55+ `$1,000` catch-up (line 3 vs. line 7 per instructions), W-2 Code W employer contributions, qualified/taxable distributions (Schedule 1 line 8f), and 20% non-qualified distribution tax (Schedule 2 line 17c, age 65+/exception waiver); excess contributions fail fast until Form 5329 lands; single taxpayer HSA per return; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Form 8959 & Schedule 2 (Part II, line 11)** | Supported | 0.9% Additional Medicare Tax on combined W-2 Box 5 wages (Part I) and Schedule SE net earnings (Part II) above `$200k`/`$250k`/`$125k` (Schedule 2 line 11 -> 1040 line 23) plus Part V W-2 Box 6 withholding reconciliation -> Form 1040 line 25c (incl. refund of over-withheld Additional Medicare Tax on MFJ returns); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Form 8960 & Schedule 2 (Part II, line 12)** | Supported | 3.8% Net Investment Income Tax (`magi_niit` kept distinct) flowing through Form 8960 -> Schedule 2 lines 12/21 -> Form 1040 line 23; pinned 2025 PDF maps |
| `us_fed-2025` | **Federal Form 8995 (QBI, simplified)** | Supported | IRC §199A 20% Qualified Business Income deduction on sole-proprietorship QBI (`Schedule C line 31 - Schedule 1 line 15`) and 1099-DIV Box 5 REIT/PTP dividends, prior-year loss carryforwards, and 20% ordinary taxable-income limitation -> Form 1040 line 13a; taxable income above 2025 simplified thresholds (`$197,300`, `$394,600` MFJ) fails fast until Form 8995-A lands; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule 3 (Parts I & II)** | Supported | Part I line 1: direct Foreign Tax Credit (`f1099_div.foreign_tax_paid`) up to `$300` (`$600` MFJ) via IRC §904(j) -> 1040 line 20 (exceeds-threshold fails fast until Form 1116 lands). Part II: extension payments (line 10) and per-person multi-employer excess Social Security tax above `$10,918.20` (line 11, single-employer overwithholding fails fast) -> line 15 -> 1040 line 31; pinned 2025 PDF map |
| `us_nc-2025` | **North Carolina Form D-400** | Supported | Full-year resident, 4.25% flat rate, NC Child Deduction (lines 10a/10b, 2025 AGI table `$3,000`–`$0`), independent standard vs. itemized deduction selection (line 11), withholding & estimated payments; starts from Federal AGI (line 6), automatically excluding IRC §199A QBI; pinned 2025 Web-Fill PDF map (AES-256) |
| `us_nc-2025` | **North Carolina D-400 Schedule A** | Supported | Home mortgage interest + real estate property tax capped at `$20,000` combined (no state income tax deduction), charitable contributions, medical >7.5% Federal AGI, claim-of-right repayment; pinned 2025 Web-Fill PDF map (AES-256) |
| `us_nc-2025` | **North Carolina D-400 Schedule S** | Supported | Part A additions (non-NC muni interest, lines 1/16 -> D-400 line 7) and Part B deductions (US Treasury interest, lines 18/41 -> D-400 line 9); pinned 2025 Web-Fill PDF map (AES-256) |

## 2. Not Yet Supported

- **Form 1116** (Foreign Tax Credit above the `$300` / `$600` MFJ direct-election
  threshold — fails fast today) and **Form 8995-A** (QBI above `$197,300` /
  `$394,600` MFJ W-2 wage / UBIA / SSTB phase-in — fails fast today).
- **Schedule 1-A** (2025 additional deductions feeding Form 1040 line 13b) and
  **Form 8283** noncash charity > `$500` / 30% capital-gain-property limits.
- **Retirement & Social Security** (1099-R, SSA-1099, Traditional IRA / Pub.
  590-A interaction, dual-spouse separate Form 8889 HSAs, Form 5329 excess HSA tax).
- **Rentals, equity comp, and multiple Schedule C businesses** (Form 6251 AMT,
  Form 8801, Schedule E / Form 8582, multi-business Schedule C/SE).
- **Part-year / nonresident state returns** (NC Schedule PN, D-400TC) and
  states other than North Carolina.
- **Electronic filing (IRS MeF / state e-file)**: `taks` + `takspaks` produce
  print-and-mail official PDFs and line-by-line audit/transcription tables.
