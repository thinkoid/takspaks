# Case 04 — Married Homeowners with Two Children & HSA (MFJ, NC)

- **Taxpayers**: Elena M. Vance & David T. Vance (MFJ, 2 children under 17, Wake County, NC)
- **Files**: `starter.facts` (includes spouse, 2 dependents, family HSA,
  mortgage/property-tax/charity itemized inputs), `complete.facts`, plus
  generated `w2_taxpayer.pdf` (includes Box 12 Code W `$2,000` employer HSA
  contribution), `w2_spouse.pdf`, `1099_int.pdf`, `1099_div.pdf`
- **Forms exercised**: Form 1040, Schedule A (`$36,600` itemized), Schedule 1,
  Schedule B, Schedule D (cap gain dist.), Schedule 8812 (`$4,400` CTC),
  Form 8889 (HSA), NC Form D-400, NC Schedule A (`$20,000` cap + `$7,500`
  charity = `$27,500`), NC Child Deduction (`$1,000`).

*Note*: after importing `w2_spouse.pdf`, set its `owner` to `spouse` if you want
per-person attribution on the return (both owners combine identically on MFJ
wages and withholding).

## Expected Outcome (2025)

| Return | AGI / Taxable | Total Tax | Withholding | Refund / Owed |
|---|---|---|---|---|
| Federal Form 1040 | `$132,530` / `$95,930` | `$6,232` | `$11,000` | **Refund `$4,768`** |
| NC Form D-400 | `$132,530` / `$104,030` | `$4,421` | `$4,500` | **Refund `$79`** |
