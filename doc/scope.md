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
| `us_fed-2025` | **Federal Schedule B** | Supported | Interest & ordinary dividend payer tables (`f1099_int`, `f1099_div`), `$1,500` filing threshold, and Part III foreign account/trust checkboxes (lines 7a/7b/8); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule D** | Supported | Short-term & long-term netting from Form 8949 (lines `1b`, `2`, `8b`, `9`), prior-year carryovers (from `prior_year` facts), `-$3,000` (`-$1,500` MFS) loss cap; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Form 8949** | Supported | Boxes A & B (short-term basis reported / not reported), Boxes D & E (long-term basis reported / not reported), adjustment code `(f)` & amount `(g)` (e.g. wash-sale code `W`), automatic multi-page overflow and category page cloning; pinned 2025 PDF map |
| `us_fed-2025` | **Federal Schedule 1** | Supported | Structural hub: Part I taxable state tax refund (line 1) & 1099-G unemployment compensation (line 7 -> 1040 line 8); Part II educator expenses (line 11, `$300`/educator), 1099-INT early withdrawal penalty (line 18), and 1098-E student loan interest deduction (line 21, IRC §221 with dedicated `magi_student_loan` phaseout -> 1040 line 10); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Form 8959 & Schedule 2 (Part II, line 11)** | Supported | 0.9% Additional Medicare Tax on combined W-2 Box 5 wages above `$200k`/`$250k`/`$125k` (Schedule 2 line 11 -> 1040 line 23) plus Part V W-2 Box 6 withholding reconciliation -> Form 1040 line 25c (incl. refund of over-withheld Additional Medicare Tax on MFJ returns); pinned 2025 PDF map |
| `us_fed-2025` | **Federal Form 8960 & Schedule 2 (Part II, line 12)** | Supported | 3.8% Net Investment Income Tax (`magi_niit` kept distinct) flowing through Form 8960 -> Schedule 2 lines 12/21 -> Form 1040 line 23; pinned 2025 PDF maps |
| `us_fed-2025` | **Federal Schedule 3 (Parts I & II)** | Supported | Part I line 1: direct Foreign Tax Credit (`f1099_div.foreign_tax_paid`) up to `$300` (`$600` MFJ) via IRC §904(j) -> 1040 line 20 (exceeds-threshold fails fast until Form 1116 lands). Part II: extension payments (line 10) and per-person multi-employer excess Social Security tax above `$10,918.20` (line 11, single-employer overwithholding fails fast) -> line 15 -> 1040 line 31; pinned 2025 PDF map |
| `us_nc-2025` | **North Carolina Form D-400** | Supported | Full-year resident, 4.25% flat rate, NC standard deduction, withholding & estimated payments; pinned 2025 Web-Fill PDF map (AES-256) |
| `us_nc-2025` | **North Carolina D-400 Schedule S** | Supported | Part A additions (non-NC muni interest, lines 1/16 -> D-400 line 7) and Part B deductions (US Treasury interest, lines 18/41 -> D-400 line 9); pinned 2025 Web-Fill PDF map (AES-256) |

## 2. Not Yet Supported

- **Form 1116** (Foreign Tax Credit above the `$300` / `$600` MFJ direct-election
  threshold — fails fast today).
- **Schedule A** (itemized deductions — Federal and NC) and **Schedule 1-A**
  (2025 additional deductions).
- **Dependents & child credits** (Schedule 8812 CTC/ODC, NC Child Deduction).
- **Retirement & Social Security** (1099-R, SSA-1099, Traditional IRA / Pub.
  590-A interaction, HSA Form 8889).
- **Self-employment, rentals, and equity comp** (Schedule C, Schedule SE,
  Form 8995 QBI, Form 6251 AMT, Schedule E / Form 8582).
- **Part-year / nonresident state returns** (NC Schedule PN, D-400TC) and
  states other than North Carolina.
- **Electronic filing (IRS MeF / state e-file)**: `taks` + `takspaks` produce
  print-and-mail official PDFs and line-by-line audit/transcription tables.
