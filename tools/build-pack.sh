#!/bin/sh
#
# build-pack.sh - Assemble and sign a deterministic .takspak archive.
#
# Usage:
#   ./tools/build-pack.sh --pack <packs/YYYY/name> --templates-dir <dir> \
#       (--key <ed25519.key> | --unsigned) [--out-dir <dir>]
#
# Options:
#   -p, --pack <dir>           Pack source directory containing pack.tsv
#   -t, --templates-dir <dir>  Directory holding SHA-256-verified blank PDFs
#   -k, --key <path>           Ed25519 private key PEM (prompts if encrypted)
#   -o, --out-dir <dir>        Output directory for .takspak (default: dist)
#   --unsigned                 Build without MANIFEST.sha256.sig (dev/testing only)
#   -h, --help                 Show this help

###### Defaults and helpers

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)

PACK_DIR=""
TEMPLATES_DIR=""
KEY_PATH=""
OUT_DIR="dist"
UNSIGNED=0

usage() {
    cat <<'EOF'
Usage: build-pack.sh --pack <dir> --templates-dir <dir> (--key <pem> | --unsigned) [options]

Assemble a deterministic .takspak ZIP archive from a pack source directory and
SHA-256-verified blank PDF templates, write MANIFEST.sha256, and sign it with
Ed25519 (MANIFEST.sha256.sig).

Options:
  -p, --pack <dir>           Pack source directory containing pack.tsv
  -t, --templates-dir <dir>  Directory holding verified blank PDFs
  -k, --key <path>           Ed25519 private key PEM (OpenSSL PKCS#8)
  -o, --out-dir <dir>        Output directory (default: dist)
  --unsigned                 Skip Ed25519 signing (for local testing only)
  -h, --help                 Show this help
EOF
}

sha256_file() {
    target="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -- "${target}" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -- "${target}" | awk '{print $1}'
    else
        printf 'build-pack: neither sha256sum nor shasum found\n' >&2
        return 1
    fi
}

read_pack_field() {
    tsv="$1"
    want="$2"
    TAB=$(printf '\t')
    while IFS="${TAB}" read -r k v extra; do
        case "${k}" in
            ""|\#*) continue ;;
        esac
        if [ "${k}" = "${want}" ]; then
            printf '%s\n' "${v}"
            return 0
        fi
    done < "${tsv}"
    return 1
}

###### Argument parsing

while [ $# -gt 0 ]; do
    case "$1" in
        -p|--pack)
            if [ $# -lt 2 ]; then
                printf 'build-pack: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            PACK_DIR="$2"
            shift 2
            ;;
        -t|--templates-dir)
            if [ $# -lt 2 ]; then
                printf 'build-pack: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            TEMPLATES_DIR="$2"
            shift 2
            ;;
        -k|--key)
            if [ $# -lt 2 ]; then
                printf 'build-pack: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            KEY_PATH="$2"
            shift 2
            ;;
        -o|--out-dir)
            if [ $# -lt 2 ]; then
                printf 'build-pack: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            OUT_DIR="$2"
            shift 2
            ;;
        --unsigned)
            UNSIGNED=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'build-pack: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

###### Validation

if [ -z "${PACK_DIR}" ] || [ ! -f "${PACK_DIR}/pack.tsv" ]; then
    printf 'build-pack: valid --pack directory containing pack.tsv is required\n' >&2
    exit 2
fi

if [ -z "${TEMPLATES_DIR}" ] || [ ! -d "${TEMPLATES_DIR}" ]; then
    printf 'build-pack: valid --templates-dir is required\n' >&2
    exit 2
fi

if [ "${UNSIGNED}" -eq 0 ] && [ -z "${KEY_PATH}" ]; then
    printf 'build-pack: pass --key <ed25519.key> to sign, or --unsigned for local dev\n' >&2
    exit 2
fi

if [ "${UNSIGNED}" -eq 1 ] && [ -n "${KEY_PATH}" ]; then
    printf 'build-pack: --key and --unsigned are mutually exclusive\n' >&2
    exit 2
fi

if [ -n "${KEY_PATH}" ] && [ ! -f "${KEY_PATH}" ]; then
    printf 'build-pack: signing key not found: %s\n' "${KEY_PATH}" >&2
    exit 1
fi

if ! command -v zip >/dev/null 2>&1; then
    printf 'build-pack: zip is required\n' >&2
    exit 1
fi

if [ "${UNSIGNED}" -eq 0 ] && ! command -v openssl >/dev/null 2>&1; then
    printf 'build-pack: openssl is required for signing\n' >&2
    exit 1
fi

PACK_DIR=$(CDPATH= cd -- "${PACK_DIR}" && pwd)
TEMPLATES_DIR=$(CDPATH= cd -- "${TEMPLATES_DIR}" && pwd)
if [ -n "${KEY_PATH}" ]; then
    KEY_DIR=$(CDPATH= cd -- "$(dirname -- "${KEY_PATH}")" && pwd)
    KEY_PATH="${KEY_DIR}/$(basename -- "${KEY_PATH}")"
fi

PACK_ID=$(read_pack_field "${PACK_DIR}/pack.tsv" "id")
TAX_YEAR=$(read_pack_field "${PACK_DIR}/pack.tsv" "tax_year")
REVISION=$(read_pack_field "${PACK_DIR}/pack.tsv" "revision")
SCHEMA_REL=$(read_pack_field "${PACK_DIR}/pack.tsv" "schema")
PROVIDES_SCHEMA=$(read_pack_field "${PACK_DIR}/pack.tsv" "provides_schema" || printf 'no')

if [ -z "${PACK_ID}" ] || [ -z "${TAX_YEAR}" ] || [ -z "${REVISION}" ]; then
    printf 'build-pack: pack.tsv must define id, tax_year, and revision\n' >&2
    exit 1
fi

if ! mkdir -p -- "${OUT_DIR}"; then
    printf 'build-pack: cannot create output directory: %s\n' "${OUT_DIR}" >&2
    exit 1
fi
OUT_DIR=$(CDPATH= cd -- "${OUT_DIR}" && pwd)

###### Stage pack contents

STAGE_ROOT=$(mktemp -d)
if [ $? -ne 0 ] || [ ! -d "${STAGE_ROOT}" ]; then
    printf 'build-pack: mktemp -d failed\n' >&2
    exit 1
fi

cleanup() {
    rm -rf -- "${STAGE_ROOT}"
}
trap cleanup EXIT INT TERM

STAGE="${STAGE_ROOT}/pack"
mkdir -p "${STAGE}/rules" "${STAGE}/maps" "${STAGE}/templates" || exit 1

cp -- "${PACK_DIR}/pack.tsv" "${STAGE}/pack.tsv" || exit 1

if [ "${PROVIDES_SCHEMA}" = "yes" ]; then
    if [ -z "${SCHEMA_REL}" ]; then
        printf 'build-pack: provides_schema=yes requires schema field in pack.tsv\n' >&2
        exit 1
    fi
    SCHEMA_BASE=$(basename -- "${SCHEMA_REL}")
    SCHEMA_SRC="${REPO_ROOT}/schemas/${TAX_YEAR}/${SCHEMA_BASE}"
    if [ ! -f "${SCHEMA_SRC}" ]; then
        printf 'build-pack: schema source not found: %s\n' "${SCHEMA_SRC}" >&2
        exit 1
    fi
    mkdir -p "${STAGE}/$(dirname -- "${SCHEMA_REL}")" || exit 1
    cp -- "${SCHEMA_SRC}" "${STAGE}/${SCHEMA_REL}" || exit 1
fi

RULES_COUNT=0
for f in "${PACK_DIR}"/rules/*.rules; do
    if [ -f "${f}" ]; then
        cp -- "${f}" "${STAGE}/rules/" || exit 1
        RULES_COUNT=$((RULES_COUNT + 1))
    fi
done
if [ "${RULES_COUNT}" -eq 0 ]; then
    printf 'build-pack: no .rules files found under %s/rules\n' "${PACK_DIR}" >&2
    exit 1
fi

MAPS_COUNT=0
for f in "${PACK_DIR}"/maps/*.formmap; do
    if [ -f "${f}" ]; then
        cp -- "${f}" "${STAGE}/maps/" || exit 1
        MAPS_COUNT=$((MAPS_COUNT + 1))
    fi
done
if [ "${MAPS_COUNT}" -eq 0 ]; then
    printf 'build-pack: no .formmap files found under %s/maps\n' "${PACK_DIR}" >&2
    exit 1
fi

if [ ! -f "${PACK_DIR}/templates.tsv" ]; then
    printf 'build-pack: templates.tsv missing in %s\n' "${PACK_DIR}" >&2
    exit 1
fi
cp -- "${PACK_DIR}/templates.tsv" "${STAGE}/templates.tsv" || exit 1

TAB=$(printf '\t')
TMPL_COUNT=0
while IFS="${TAB}" read -r juris form_id filename expected_sha url extra; do
    case "${juris}" in
        ""|\#*) continue ;;
    esac
    src="${TEMPLATES_DIR}/${filename}"
    if [ ! -f "${src}" ]; then
        printf 'build-pack: missing blank template PDF: %s\n' "${src}" >&2
        exit 1
    fi
    actual_sha=$(sha256_file "${src}")
    if [ $? -ne 0 ]; then
        exit 1
    fi
    if [ "${actual_sha}" != "${expected_sha}" ]; then
        printf 'build-pack: SHA-256 mismatch for %s (expected %s, got %s)\n' \
            "${src}" "${expected_sha}" "${actual_sha}" >&2
        exit 1
    fi
    cp -- "${src}" "${STAGE}/templates/${filename}" || exit 1
    TMPL_COUNT=$((TMPL_COUNT + 1))
done < "${PACK_DIR}/templates.tsv"

if [ "${TMPL_COUNT}" -eq 0 ]; then
    printf 'build-pack: no templates listed in %s/templates.tsv\n' "${PACK_DIR}" >&2
    exit 1
fi

###### Generate MANIFEST.sha256 and optional Ed25519 signature

MANIFEST_OUT="${STAGE}/MANIFEST.sha256"
: > "${MANIFEST_OUT}" || exit 1

(
    cd "${STAGE}" || exit 1
    find . -type f ! -name 'MANIFEST.sha256' ! -name 'MANIFEST.sha256.sig' \
        | sed 's|^\./||' \
        | LC_ALL=C sort
) > "${STAGE_ROOT}/files.list" || exit 1

while IFS= read -r rel; do
    digest=$(sha256_file "${STAGE}/${rel}")
    if [ $? -ne 0 ]; then
        exit 1
    fi
    printf '%s  %s\n' "${digest}" "${rel}" >> "${MANIFEST_OUT}" || exit 1
done < "${STAGE_ROOT}/files.list"

if [ "${UNSIGNED}" -eq 0 ]; then
    if ! openssl pkeyutl -sign -rawin \
            -inkey "${KEY_PATH}" \
            -in "${MANIFEST_OUT}" \
            -out "${STAGE}/MANIFEST.sha256.sig"; then
        printf 'build-pack: Ed25519 signing failed\n' >&2
        exit 1
    fi
fi

###### Assemble deterministic .takspak ZIP

OUT_FILE="${OUT_DIR}/${PACK_ID}-r${REVISION}.takspak"
TMP_ZIP="${OUT_FILE}.tmp.$$"
rm -f -- "${TMP_ZIP}"

# Normalize mtime for reproducible archives.
find "${STAGE}" -exec touch -t 202501010000.00 -- {} + || exit 1

(
    cd "${STAGE}" || exit 1
    find . -type f | sed 's|^\./||' | LC_ALL=C sort \
        | zip -q -X -@ "${TMP_ZIP}"
)
if [ $? -ne 0 ]; then
    rm -f -- "${TMP_ZIP}"
    printf 'build-pack: zip assembly failed\n' >&2
    exit 1
fi

if ! mv -f -- "${TMP_ZIP}" "${OUT_FILE}"; then
    rm -f -- "${TMP_ZIP}"
    printf 'build-pack: failed to move archive into place\n' >&2
    exit 1
fi

ARCHIVE_SHA=$(sha256_file "${OUT_FILE}")
if [ "${UNSIGNED}" -eq 1 ]; then
    SIG_STATE="unsigned"
else
    SIG_STATE="signed"
fi
printf 'BUILT   %s (%s, %d rules, %d maps, %d templates, sha256=%s)\n' \
    "${OUT_FILE}" "${SIG_STATE}" "${RULES_COUNT}" "${MAPS_COUNT}" "${TMPL_COUNT}" "${ARCHIVE_SHA}"
exit 0
