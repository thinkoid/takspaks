#!/bin/sh
#
# verify-pack.sh - Offline integrity and Ed25519 signature verifier for .takspak archives.
#
# Usage:
#   ./tools/verify-pack.sh --pack <file.takspak> [--pubkey <keys/release.pub>] [--allow-unsigned]

###### Defaults and helpers

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)

PACK_FILE=""
PUBKEY="${REPO_ROOT}/keys/release.pub"
ALLOW_UNSIGNED=0

usage() {
    cat <<'EOF'
Usage: verify-pack.sh --pack <file.takspak> [options]

Verify a .takspak archive completely offline:
  1. Reject absolute paths, path traversal (..), or symlinks in archive entries.
  2. Verify Ed25519 signature MANIFEST.sha256.sig over MANIFEST.sha256 (unless --allow-unsigned).
  3. Verify SHA-256 of every file listed in MANIFEST.sha256.
  4. Reject any archive file not covered by MANIFEST.sha256.

Options:
  -p, --pack <file>      Path to .takspak archive
  -k, --pubkey <path>    Ed25519 SPKI PEM public key (default: keys/release.pub)
  --allow-unsigned       Allow archives without MANIFEST.sha256.sig (dev/testing only)
  -h, --help             Show this help
EOF
}

sha256_file() {
    target="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -- "${target}" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -- "${target}" | awk '{print $1}'
    else
        printf 'verify-pack: neither sha256sum nor shasum found\n' >&2
        return 1
    fi
}

###### Argument parsing

while [ $# -gt 0 ]; do
    case "$1" in
        -p|--pack)
            if [ $# -lt 2 ]; then
                printf 'verify-pack: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            PACK_FILE="$2"
            shift 2
            ;;
        -k|--pubkey)
            if [ $# -lt 2 ]; then
                printf 'verify-pack: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            PUBKEY="$2"
            shift 2
            ;;
        --allow-unsigned)
            ALLOW_UNSIGNED=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'verify-pack: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

###### Validation

if [ -z "${PACK_FILE}" ] || [ ! -f "${PACK_FILE}" ]; then
    printf 'verify-pack: archive not found: %s\n' "${PACK_FILE}" >&2
    exit 1
fi

if ! command -v unzip >/dev/null 2>&1; then
    printf 'verify-pack: unzip is required\n' >&2
    exit 1
fi

if [ "${ALLOW_UNSIGNED}" -eq 0 ]; then
    if [ ! -f "${PUBKEY}" ]; then
        printf 'verify-pack: public key not found: %s\n' "${PUBKEY}" >&2
        exit 1
    fi
    if ! command -v openssl >/dev/null 2>&1; then
        printf 'verify-pack: openssl is required for signature verification\n' >&2
        exit 1
    fi
fi

###### Pre-extraction path safety inspection

WORK=$(mktemp -d)
if [ $? -ne 0 ] || [ ! -d "${WORK}" ]; then
    printf 'verify-pack: mktemp -d failed\n' >&2
    exit 1
fi

cleanup() {
    rm -rf -- "${WORK}"
}
trap cleanup EXIT INT TERM

if ! unzip -Z1 -- "${PACK_FILE}" > "${WORK}/entries.raw"; then
    printf 'verify-pack: cannot read ZIP archive: %s\n' "${PACK_FILE}" >&2
    exit 1
fi

while IFS= read -r entry; do
    case "${entry}" in
        /*|..|../*|*/..|*/../*)
            printf 'verify-pack: unsafe archive path rejected: %s\n' "${entry}" >&2
            exit 1
            ;;
    esac
done < "${WORK}/entries.raw"

# Reject symlinks recorded in ZIP external attributes (mode starts with 'l').
if unzip -Z -- "${PACK_FILE}" | awk '$1 ~ /^l/ { found=1 } END { exit !found }'; then
    printf 'verify-pack: symlink entry rejected in archive: %s\n' "${PACK_FILE}" >&2
    exit 1
fi

EXTRACT="${WORK}/extract"
mkdir -p "${EXTRACT}" || exit 1
if ! unzip -q -o -- "${PACK_FILE}" -d "${EXTRACT}"; then
    printf 'verify-pack: extraction failed\n' >&2
    exit 1
fi

###### Verify required files and Ed25519 signature

if [ ! -f "${EXTRACT}/pack.tsv" ]; then
    printf 'verify-pack: missing pack.tsv\n' >&2
    exit 1
fi

if [ ! -f "${EXTRACT}/MANIFEST.sha256" ]; then
    printf 'verify-pack: missing MANIFEST.sha256\n' >&2
    exit 1
fi

if [ -f "${EXTRACT}/MANIFEST.sha256.sig" ]; then
    if [ ! -f "${PUBKEY}" ]; then
        printf 'verify-pack: signature present but public key not found: %s\n' "${PUBKEY}" >&2
        exit 1
    fi
    if ! openssl pkeyutl -verify -rawin -pubin \
            -inkey "${PUBKEY}" \
            -sigfile "${EXTRACT}/MANIFEST.sha256.sig" \
            -in "${EXTRACT}/MANIFEST.sha256" >/dev/null 2>&1; then
        printf 'verify-pack: Ed25519 signature verification FAILED for %s\n' "${PACK_FILE}" >&2
        exit 1
    fi
    SIG_STATUS="Ed25519 OK"
elif [ "${ALLOW_UNSIGNED}" -eq 1 ]; then
    SIG_STATUS="unsigned (allowed)"
else
    printf 'verify-pack: missing MANIFEST.sha256.sig (pass --allow-unsigned only for dev builds)\n' >&2
    exit 1
fi

###### Verify every manifest digest and reject unlisted archive entries

: > "${WORK}/manifest_paths.raw" || exit 1
CHECKED=0

while IFS= read -r line; do
    if [ -z "${line}" ]; then
        continue
    fi
    expected_sha=$(printf '%s\n' "${line}" | awk '{print $1}')
    rel=$(printf '%s\n' "${line}" | sed 's/^[0-9a-fA-F]\{64\}  //')
    if [ -z "${expected_sha}" ] || [ -z "${rel}" ] || [ "${rel}" = "${line}" ]; then
        printf 'verify-pack: malformed MANIFEST.sha256 line: %s\n' "${line}" >&2
        exit 1
    fi
    case "${rel}" in
        /*|..|../*|*/..|*/../*)
            printf 'verify-pack: unsafe manifest path rejected: %s\n' "${rel}" >&2
            exit 1
            ;;
    esac
    target="${EXTRACT}/${rel}"
    if [ ! -f "${target}" ]; then
        printf 'verify-pack: missing file listed in manifest: %s\n' "${rel}" >&2
        exit 1
    fi
    actual_sha=$(sha256_file "${target}")
    if [ $? -ne 0 ]; then
        exit 1
    fi
    if [ "${actual_sha}" != "${expected_sha}" ]; then
        printf 'verify-pack: SHA-256 mismatch for %s (expected %s, got %s)\n' \
            "${rel}" "${expected_sha}" "${actual_sha}" >&2
        exit 1
    fi
    printf '%s\n' "${rel}" >> "${WORK}/manifest_paths.raw"
    CHECKED=$((CHECKED + 1))
done < "${EXTRACT}/MANIFEST.sha256"

if [ "${CHECKED}" -eq 0 ]; then
    printf 'verify-pack: empty MANIFEST.sha256\n' >&2
    exit 1
fi

LC_ALL=C sort -u "${WORK}/manifest_paths.raw" > "${WORK}/manifest_paths.sorted"

(
    cd "${EXTRACT}" || exit 1
    find . -type f ! -name 'MANIFEST.sha256' ! -name 'MANIFEST.sha256.sig' \
        | sed 's|^\./||' \
        | LC_ALL=C sort
) > "${WORK}/actual_paths.sorted"

if ! diff -u "${WORK}/manifest_paths.sorted" "${WORK}/actual_paths.sorted" >&2; then
    printf 'verify-pack: archive file set does not match MANIFEST.sha256\n' >&2
    exit 1
fi

printf 'OK      %s (%s, %d files verified)\n' "${PACK_FILE}" "${SIG_STATUS}" "${CHECKED}"
exit 0
