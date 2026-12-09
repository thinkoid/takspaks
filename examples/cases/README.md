# Synthetic 2025 Demo Cases

A portfolio of seven fictional North Carolina taxpayers/households covering
all 11 PDF document extractors in `taks` (`W-2`, `1099-INT`, `1099-DIV`,
`1099-R`, `SSA-1099`, `1099-NEC`, `1099-B`, `1099-G`, `1098-E`, `Form 3921`,
`Schedule K-1`) plus consolidated multi-form brokerage statements.

All names, addresses, SSNs (`000-00-XXXX`), and EINs (`00-XXXXXXX`) are
fictional.

## Generate the Synthetic Input PDFs

Synthetic PDFs stay out of git and are generated on demand from each case's
`complete.facts` reference file:

```sh
./tools/make-demo-cases
```

Remove generated PDFs with `./tools/make-demo-cases --clean`, or stage a clean
folder tree (for example, to copy to a GrapheneOS device via `adb push`) with:

```sh
./tools/make-demo-cases --out /tmp/taks-demo-cases
adb push /tmp/taks-demo-cases /sdcard/Download/taks-demo-cases
```

## Portfolio

| Directory | Persona | Generated PDFs | Key forms exercised | Federal | NC |
|---|---|---|---|---|---|
| `01-salaried-engineer/` | Single NC engineer | `w2.pdf`, `1099_int.pdf`, `1098_e.pdf` | 1040, Sched 1, D-400, NC Sched S | Refund `$1,142` | Refund `$195` |
| `02-line-cook/` | Hospitality line cook | `w2.pdf`, `1099_g.pdf` | 1040, Sched 1, Sched 1-A (tips & OT), D-400 | Refund `$1,452` | Refund `$158` |
| `03-gig-driver/` | Rideshare / delivery contractor | `1099_nec_metroride_platforms_inc.pdf`, `1099_nec_swiftbite_logistics_llc.pdf` | Sched C, Sched SE, Sched 1/2, 8995 (QBI), D-400 | Refund `$1,213` | Refund `$268` |
| `04-family-homeowners/` | Married couple, 2 kids, HSA | `w2_taxpayer.pdf`, `w2_spouse.pdf`, `1099_int.pdf`, `1099_div.pdf` | Sched A (Fed & NC), Sched B, 8812, 8889, NC Child | Refund `$4,768` | Refund `$79` |
| `05-brokerage-investor/` | High-earner + equity comp | `w2.pdf`, `brokerage_consolidated_1099.pdf`, `form_3921.pdf` | Consolidated 1099, 8949/Sched D, 8959, 8960, 6251, Sched 3, NC Sched S | Owed `$2,632` | Owed `$704` |
| `06-retirees/` | Retired couple (65+) | `1099_r.pdf`, `ssa_1099_taxpayer.pdf`, `ssa_1099_spouse.pdf`, `1099_div.pdf` | 1040 5a–6b, §86 SS, Sched 1-A Senior, NC Sched S | Refund `$3,660` | Refund `$65` |
| `07-partner-landlord/` | Small-business partner + rental | `w2.pdf`, `schedule_k1.pdf` | Sched E (Parts I & II), 8582 (PAL), Sched 1, D-400 | Owed `$2,327` | Owed `$403` |

## UI Walkthrough (Desktop or GrapheneOS)

1. Run `./tools/make-demo-cases` to populate the `*.pdf` files in each folder.
2. In `taks-desktop` (or the Android app), click **Open** and choose
   `starter.facts` inside a case directory (contains the taxpayer profile and
   any non-PDF records such as dependents, business expenses, or itemized totals).
3. Click **Import PDF**, navigate into the same case directory, and multi-select
   all `*.pdf` files.
4. Review and confirm the extracted drafts, inspect the live Federal + NC return
   summary and Audit Trace, then **Export PDFs** to preview/save the filled
   official forms.
