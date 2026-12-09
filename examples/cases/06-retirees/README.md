# Case 06 — Retired Couple 65+ (MFJ, NC)

- **Taxpayers**: Arthur W. Holloway & Beatrice L. Holloway (MFJ, both 65+, Buncombe County, NC)
- **Files**: `starter.facts`, `complete.facts`, plus generated `1099_r.pdf`,
  `ssa_1099_taxpayer.pdf`, `ssa_1099_spouse.pdf`, `1099_div.pdf`
- **Forms exercised**: Form 1040 (lines 5a/5b pension, 6a/6b IRC §86 taxable
  Social Security `$33,370`, 65+ standard deduction `$34,700`), Schedule 1-A
  Part V (`$12,000` Enhanced Senior Deduction), Schedule B, NC Form D-400,
  NC Schedule S (100% Social Security exemption = `$33,370`).

*Tip*: toggle `nc_bailey_exempt` on the imported `1099-R` in the UI to watch
NC Schedule S line 20 wipe out state tax on the NC state pension live.

## Expected Outcome (2025)

| Return | AGI / Taxable | Total Tax | Withholding | Refund / Owed |
|---|---|---|---|---|
| Federal Form 1040 | `$85,570` / `$38,870` | `$3,540` | `$7,200` | **Refund `$3,660`** |
| NC Form D-400 | `$85,570` / `$26,700` | `$1,135` | `$1,200` | **Refund `$65`** |
