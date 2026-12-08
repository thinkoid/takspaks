#!/bin/sh
#
# release-packs.sh - Build, sign, and verify release .takspak archives in one pass.
#
# Usage:
#   ./tools/release-packs.sh --key <key.pem|key.asc|key.gpg> [options]
#
# Options:
#   -k, --key <path>           Ed25519 signing key (PEM or GPG-encrypted .asc/.gpg)
#   -y, --year <YYYY>          Tax year to build (default: 2025)
#   -p, --pack <dir>           Pack directory to build (repeatable; default: packs/<year>/*)
#   -t, --templates-dir <dir>  Blank PDF cache directory (default: cache/<year>)
#   -o, --out-dir <dir>        Output directory for .takspak archives (default: dist)
#   --pubkey <path>            Ed25519 SPKI PEM public key (default: keys/release.pub)
#   --taks <path>              taks CLI binary for extra --verify-pack check (default: ../taks/build/cli/taks)
#   --fetch                    Download missing blank PDFs via fetch-templates.sh first
#   -h, --help                 Show this help

###### Defaults and helpers

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "${SCRIPT_DIR}/.." && pwd)

KEY_PATH=""
TAX_YEAR="2025"
PACKS=""
TEMPLATES_DIR=""
OUT_DIR="dist"
PUBKEY="${REPO_ROOT}/keys/release.pub"
TAKS_BIN="${TAKS_BIN:-${REPO_ROOT}/../taks/build/cli/taks}"
DO_FETCH=0

usage() {
    cat <<'EOF'
Usage: release-packs.sh --key <key.pem|key.asc|key.gpg> [options]

Build, Ed25519-sign, and verify release .takspak archives. If --key is a
GPG-encrypted (.asc/.gpg) file and/or a passphrase-encrypted OpenSSL PKCS#8
key, it is decrypted into a mode-0700 RAM-backed temporary directory (/dev/shm)
once for the run and wiped automatically on exit or interrupt.

Options:
  -k, --key <path>           Ed25519 signing key (PEM or GPG-encrypted .asc/.gpg)
  -y, --year <YYYY>          Tax year to build (default: 2025)
  -p, --pack <dir>           Specific pack directory (repeatable; default: packs/<year>/*)
  -t, --templates-dir <dir>  Blank PDF cache directory (default: cache/<year>)
  -o, --out-dir <dir>        Output directory (default: dist)
  --pubkey <path>            Public key for verification (default: keys/release.pub)
  --taks <path>              taks CLI binary for --verify-pack (default: ../taks/build/cli/taks)
  --fetch                    Fetch missing blank PDF templates before building
  -h, --help                 Show this help
EOF
}

read_pack_field() {
    tsv="$1"
    want="$2"
    tab=$(printf '\t')
    while IFS="${tab}" read -r k v _; do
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

NL=$(printf '\n_')
NL=${NL%_}

while [ $# -gt 0 ]; do
    case "$1" in
        -k|--key)
            if [ $# -lt 2 ]; then
                printf 'release-packs: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            KEY_PATH="$2"
            shift 2
            ;;
        -y|--year)
            if [ $# -lt 2 ]; then
                printf 'release-packs: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            TAX_YEAR="$2"
            shift 2
            ;;
        -p|--pack)
            if [ $# -lt 2 ]; then
                printf 'release-packs: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            if [ -z "${PACKS}" ]; then
                PACKS="$2"
            else
                PACKS="${PACKS}${NL}$2"
            fi
            shift 2
            ;;
        -t|--templates-dir)
            if [ $# -lt 2 ]; then
                printf 'release-packs: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            TEMPLATES_DIR="$2"
            shift 2
            ;;
        -o|--out-dir)
            if [ $# -lt 2 ]; then
                printf 'release-packs: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            OUT_DIR="$2"
            shift 2
            ;;
        --pubkey)
            if [ $# -lt 2 ]; then
                printf 'release-packs: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            PUBKEY="$2"
            shift 2
            ;;
        --taks)
            if [ $# -lt 2 ]; then
                printf 'release-packs: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            TAKS_BIN="$2"
            shift 2
            ;;
        --fetch)
            DO_FETCH=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'release-packs: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

###### Validation

if [ -z "${KEY_PATH}" ] || [ ! -f "${KEY_PATH}" ]; then
    printf 'release-packs: valid --key path is required\n' >&2
    exit 2
fi

if [ ! -f "${PUBKEY}" ]; then
    printf 'release-packs: public key not found: %s\n' "${PUBKEY}" >&2
    exit 1
fi

if [ -z "${TEMPLATES_DIR}" ]; then
    TEMPLATES_DIR="${REPO_ROOT}/cache/${TAX_YEAR}"
fi

if [ -z "${PACKS}" ]; then
    for d in "${REPO_ROOT}/packs/${TAX_YEAR}"/*; do
        if [ -f "${d}/pack.tsv" ]; then
            if [ -z "${PACKS}" ]; then
                PACKS="${d}"
            else
                PACKS="${PACKS}${NL}${d}"
            fi
        fi
    done
fi

if [ -z "${PACKS}" ]; then
    printf 'release-packs: no packs found under packs/%s\n' "${TAX_YEAR}" >&2
    exit 1
fi

###### Ensure blank PDF templates are present and verified

OLD_IFS="${IFS}"
IFS="${NL}"
for p in ${PACKS}; do
    IFS="${OLD_IFS}"
    if [ ! -f "${p}/templates.tsv" ]; then
        printf 'release-packs: missing templates.tsv in %s\n' "${p}" >&2
        exit 1
    fi
    if [ "${DO_FETCH}" -eq 1 ]; then
        if ! "${REPO_ROOT}/tools/fetch-templates.sh" -m "${p}/templates.tsv" -o "${TEMPLATES_DIR}"; then
            exit 1
        fi
    else
        if ! "${REPO_ROOT}/tools/fetch-templates.sh" -m "${p}/templates.tsv" -o "${TEMPLATES_DIR}" --check; then
            printf 'release-packs: templates missing or stale in %s (re-run with --fetch)\n' "${TEMPLATES_DIR}" >&2
            exit 1
        fi
    fi
    IFS="${NL}"
done
IFS="${OLD_IFS}"

###### Prepare RAM-backed temporary key directory (wiped on exit/signal)

if [ -d /dev/shm ] && [ -w /dev/shm ]; then
    TMP_ROOT=$(umask 077 && mktemp -d /dev/shm/takspaks-release.XXXXXX)
else
    TMP_ROOT=$(umask 077 && mktemp -d)
fi
if [ -z "${TMP_ROOT}" ] || [ ! -d "${TMP_ROOT}" ]; then
    printf 'release-packs: failed to create secure temporary directory\n' >&2
    exit 1
fi

trap 'rm -rf -- "${TMP_ROOT}"' EXIT INT TERM

SIGN_KEY="${KEY_PATH}"

case "${KEY_PATH}" in
    *.asc|*.gpg)
        if ! command -v gpg >/dev/null 2>&1; then
            printf 'release-packs: gpg is required to decrypt %s\n' "${KEY_PATH}" >&2
            exit 1
        fi
        DEC_KEY="${TMP_ROOT}/decrypted.key"
        printf 'Decrypting %s via gpg...\n' "${KEY_PATH}"
        if ! (umask 077 && gpg --decrypt "${KEY_PATH}" > "${DEC_KEY}"); then
            printf 'release-packs: gpg decryption failed\n' >&2
            exit 1
        fi
        SIGN_KEY="${DEC_KEY}"
        ;;
esac

# Unlock passphrase-encrypted OpenSSL PKCS#8 key once into RAM so multi-pack
# builds do not re-prompt for every pack.
FIRST_LINE=$(head -n 1 -- "${SIGN_KEY}")
if [ "${FIRST_LINE}" = "-----BEGIN ENCRYPTED PRIVATE KEY-----" ]; then
    UNLOCKED_KEY="${TMP_ROOT}/unlocked.key"
    printf 'Unlocking encrypted Ed25519 private key once for this release run...\n'
    if ! (umask 077 && openssl pkey -in "${SIGN_KEY}" -out "${UNLOCKED_KEY}"); then
        printf 'release-packs: failed to unlock private key\n' >&2
        exit 1
    fi
    SIGN_KEY="${UNLOCKED_KEY}"
fi

# Sanity-check that the signing key matches the expected public key before building.
DERIVED_PUB="${TMP_ROOT}/derived.pub"
if ! openssl pkey -in "${SIGN_KEY}" -pubout -out "${DERIVED_PUB}" >/dev/null 2>&1; then
    printf 'release-packs: invalid Ed25519 private key\n' >&2
    exit 1
fi
if ! diff -u "${PUBKEY}" "${DERIVED_PUB}" >/dev/null 2>&1; then
    printf 'release-packs: private key does not match public key %s\n' "${PUBKEY}" >&2
    exit 1
fi

###### Build, sign, and verify every pack

BUILT_COUNT=0
OLD_IFS="${IFS}"
IFS="${NL}"
for p in ${PACKS}; do
    IFS="${OLD_IFS}"
    if ! "${REPO_ROOT}/tools/build-pack.sh" \
            --pack "${p}" \
            --templates-dir "${TEMPLATES_DIR}" \
            --key "${SIGN_KEY}" \
            --out-dir "${OUT_DIR}"; then
        exit 1
    fi

    pack_id=$(read_pack_field "${p}/pack.tsv" "id")
    rev=$(read_pack_field "${p}/pack.tsv" "revision")
    archive="${OUT_DIR}/${pack_id}-r${rev}.takspak"

    if ! "${REPO_ROOT}/tools/verify-pack.sh" --pack "${archive}" --pubkey "${PUBKEY}"; then
        exit 1
    fi

    if [ -x "${TAKS_BIN}" ]; then
        if ! "${TAKS_BIN}" --verify-pack "${archive}" --pack-pubkey "${PUBKEY}"; then
            exit 1
        fi
    fi

    BUILT_COUNT=$((BUILT_COUNT + 1))
    IFS="${NL}"
done
IFS="${OLD_IFS}"

printf 'Release complete: %d signed & verified pack(s) in %s\n' "${BUILT_COUNT}" "${OUT_DIR}"
exit 0
