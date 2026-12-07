# takspaks — Repository Guidelines

## Structure

- `schemas/<year>/`: immutable per-year fact schemas shared across a country's
  packs (e.g. `schemas/2025/us_individual.schema`).
- `packs/<year>/<pack>/`: self-contained jurisdiction pack source:
  - `pack.tsv`: tab-separated `key\tvalue` metadata (`format`, `id`,
    `jurisdiction`, `tax_year`, `revision`, `engine_min`, `schema`,
    `provides_schema`, `requires`, `rules`).
  - `rules/`: declarative `.rules` snapshot(s).
  - `maps/`: SHA-256-pinned `.formmap` files.
  - `templates.tsv`: official blank PDF URLs and SHA-256 digests for this pack.
- `keys/`: Ed25519 SPKI PEM public verification key(s) only. Never commit
  private keys.
- `tools/`: POSIX `sh` helpers (`fetch-templates.sh`, `build-pack.sh`,
  `verify-pack.sh`).
- `tests/`: synthetic `.facts` fixtures, golden expected outputs, and
  `verify-packs.sh`.

## Invariants

- **Immutable year snapshots**: never inherit rules or schemas across tax years.
- **No binary PDFs in git**: official blank agency PDFs stay out of git; they
  are pinned by SHA-256 in `templates.tsv` and bundled only when assembling
  release `.takspak` archives.
- **No real taxpayer data or private keys**: all fixtures and examples must be
  synthetic; signing private keys stay outside this repository.

## Verification

```sh
./tests/verify-packs.sh --taks ../taks/build/cli/taks
```
