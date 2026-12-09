# Case 05 — High-Earner Brokerage Investor with ISO Exercise (MFJ, NC)

- **Taxpayers**: Priya S. Nair & Samuel H. Cho (MFJ, Orange County, NC)
- **Files**: `starter.facts`, `complete.facts`, plus generated `w2.pdf`,
  `brokerage_consolidated_1099.pdf` (2-page consolidated statement: Page 1
  stacks `1099-INT` + `1099-DIV`, Page 2 carries the 3-lot `1099-B` table incl.
  a `$450` wash sale), and `form_3921.pdf` (`1,500` ISO shares, `$66,000` spread)
- **Forms exercised**: Form 1040, Schedule B, Form 8949 + Schedule D,
  Schedule 2, Schedule 3 (`$480` direct FTC), Form 6251 (`$9,082` AMT),
  Form 8959 (`$225` Additional Medicare Tax + `$675` overwithheld credit),
  Form 8960 (`$1,224` NIIT), NC Form D-400, NC Schedule S (`$1,600` US Treasury).

*Note*: on the wash-sale 1099-B lot (`50 sh Carolina Cloud Inc`), confirm
`adjustment_code = "W"` when reviewing the imported draft.

## Expected Outcome (2025)

| Return | AGI / Taxable | Total Tax | Payments | Refund / Owed |
|---|---|---|---|---|
| Federal Form 1040 | `$307,200` / `$275,700` | `$59,807` | `$57,175` | **Owed `$2,632`** |
| NC Form D-400 | `$307,200` / `$280,100` | `$11,904` | `$11,200` | **Owed `$704`** |
