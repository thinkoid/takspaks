# takspaks

Declarative jurisdiction packs (`.takspak`) for
[taks](https://github.com/thinkoid/taks): fact schemas, immutable tax-year rule
snapshots, official PDF AcroForm maps, and SHA-256-pinned blank template
manifests distributed as signed offline archives.

## Layout

```text
schemas/<year>/          immutable per-year fact schemas
packs/<year>/<pack>/     pack.tsv, rules/*.rules, maps/*.formmap, templates.tsv
keys/                    Ed25519 SPKI PEM public verification key(s)
examples/                synthetic end-to-end return examples
tests/                   synthetic .facts fixtures, golden outputs, verify-packs.sh
tools/                   fetch-templates.sh, build-pack.sh, verify-pack.sh
doc/scope.md             supported vs. unsupported forms and regimes
```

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
- **Offline, verifiable distribution**: each `.takspak` is a deterministic ZIP
  containing `pack.tsv`, `MANIFEST.sha256`, an Ed25519 signature
  `MANIFEST.sha256.sig` over `MANIFEST.sha256`, the pack's schemas/rules/maps,
  and SHA-256-verified blank PDFs. Verifiers reject unlisted members and path
  traversal before extraction.

## Usage

Fetch and verify official blank 2025 PDF templates into `cache/2025/`:

```sh
./tools/fetch-templates.sh -o cache/2025
```

Build, sign, and double-verify all 2025 `.takspak` archives in one pass
(accepts a plain PEM, passphrase-encrypted PKCS#8 PEM, or GPG-encrypted
`.asc`/`.gpg` key; decrypts once into RAM-backed `/dev/shm` and wipes on exit):

```sh
./tools/release-packs.sh --key /path/to/takspaks-release.key.asc
```

Or build and sign a single `.takspak` archive directly:

```sh
./tools/build-pack.sh \
    --pack packs/2025/us_fed \
    --templates-dir cache/2025 \
    --key /path/to/takspaks-release.key \
    --out-dir dist
```

Verify a `.takspak` archive offline against [keys/release.pub](keys/release.pub):

```sh
./tools/verify-pack.sh --pack dist/us_fed-2025-r1.takspak
```

Run the full pack validation and reconciliation suite against a built `taks`
binary:

```sh
./tests/verify-packs.sh --taks ../taks/build/cli/taks
# Or include live template, archive, and PDF-fill checks:
./tests/verify-packs.sh --taks ../taks/build/cli/taks --templates-dir cache/2025
```

## Scope

Initial target: 2025 US Federal (`us_fed-2025`) and North Carolina
(`us_nc-2025`) packs, followed by additional tax years and jurisdictions. See
[doc/scope.md](doc/scope.md) for the current supported/unsupported matrix.

## License

GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`). Official
blank government PDF templates referenced by manifest remain works of their
respective agencies and are not committed to this repository.
