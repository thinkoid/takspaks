# 2025 North Carolina W-2 Demo

A self-contained synthetic example showing one fictional North Carolina
taxpayer (`return.facts`, single filer, one W-2) evaluated across both the
2025 US Federal Form 1040 (`us_fed-2025`) and North Carolina Form D-400
(`us_nc-2025`) rule snapshots.

## 1. Evaluate Federal and North Carolina returns

From the `takspaks` repository root (assuming `taks` is built at
`../taks/build/cli/taks`):

```sh
../taks/build/cli/taks \
    --schema schemas/2025/us_individual.schema \
    --facts examples/nc_w2_2025/return.facts \
    --rules packs/2025/us_fed/rules/us_fed_2025.rules \
    --rules packs/2025/us_nc/rules/us_nc_2025.rules \
    --trace
```

Expected highlights:

| Return | Line | Value | Basis |
|---|---|---|---|
| Federal Form 1040 | 1a / 9 / 11a | `$85,000` | W-2 Box 1 wages / AGI |
| Federal Form 1040 | 12e / 14 | `$15,750` | 2025 Single standard deduction |
| Federal Form 1040 | 15 | `$69,250` | Taxable income |
| Federal Form 1040 | 16 / 24 | `$10,155` | 2025 IRS Tax Table midpoint `$69,275` |
| Federal Form 1040 | 25a / 33 | `$11,500` | Federal withholding |
| Federal Form 1040 | 34 / 35a | `$1,345` | Federal refund |
| NC Form D-400 | 6 / 8 | `$85,000` | Federal AGI (imported from `federal`) |
| NC Form D-400 | 11 / 12a | `$12,750` | 2025 NC Single standard deduction |
| NC Form D-400 | 12b / 14 | `$72,250` | NC taxable income |
| NC Form D-400 | 15 / 19 | `$3,071` | 4.25% flat rate (`$3,070.625` rounded) |
| NC Form D-400 | 20a / 23 | `$3,200` | NC withholding |
| NC Form D-400 | 28 / 34 | `$129` | NC refund |

## 2. Fill official 2025 IRS Form 1040 and NC Form D-400 PDFs

Requires a `taks` build with the `ypdf` backend enabled.

Download and SHA-256-verify the pinned official blank 2025 templates into
`cache/2025/`:

```sh
./tools/fetch-templates.sh -m packs/2025/us_fed/templates.tsv -o cache/2025
./tools/fetch-templates.sh -m packs/2025/us_nc/templates.tsv -o cache/2025
```

Fill the active return packet in a single pass (`--maps-dir` matches templates
by SHA-256, skips unused schedules automatically, and `--flatten` stamps vector
text and checkmarks for print-ready output):

```sh
../taks/build/cli/taks \
    --schema schemas/2025/us_individual.schema \
    --facts examples/nc_w2_2025/return.facts \
    --rules packs/2025/us_fed/rules/us_fed_2025.rules \
    --rules packs/2025/us_nc/rules/us_nc_2025.rules \
    --maps-dir packs/2025 \
    --templates-dir cache/2025 \
    --out-dir /tmp/nc_w2_packet_2025 \
    --flatten
```
