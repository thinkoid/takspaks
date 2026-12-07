# takspaks

Declarative jurisdiction packs (`.takspak`) for
[taks](https://github.com/thinkoid/taks): fact schemas, immutable tax-year rule
snapshots, official PDF AcroForm maps, and SHA-256-pinned blank template
manifests distributed as signed offline archives.

## Architecture

- **Engine-data separation**: keeps country- and year-specific tax law, form
  layouts, and template manifests out of `taks` so `libtaks` remains a pure,
  jurisdiction- and year-agnostic evaluator.
- **Immutable year snapshots**: each `(jurisdiction, tax_year)` pack is
  self-contained with no cross-year inheritance.
- **Source in git, binaries in releases**: plain-text schemas (`.schema`),
  declarative rules (`.rules`), AcroForm maps (`.formmap`), and template
  manifests (`templates.tsv` pinning official URLs and SHA-256 digests) live in
  git. Official blank government PDFs stay out of git and are fetched and
  verified only when assembling release `.takspak` archives.
- **Offline, verifiable distribution**: releases publish per-`(jurisdiction,
  tax_year)` `.takspak` archives verified with Ed25519 signatures and SHA-256
  digests, so CLI tools and zero-`INTERNET` mobile clients can verify and
  install packs completely offline.

## Scope

Initial target: 2025 US Federal (`us_fed`) and North Carolina (`us_nc`) packs,
followed by additional tax years and jurisdictions.

## License

GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`). Official
blank government PDF templates referenced by manifest remain works of their
respective agencies and are not committed to this repository.
