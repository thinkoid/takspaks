#!/bin/sh
#
# fetch-templates.sh - Download and SHA-256-verify pinned official blank PDF forms.
#
# Usage:
#   ./tools/fetch-templates.sh [options]
#
# Options:
#   -m, --manifest <path>   Template manifest TSV (repeatable; default: all packs/2025/*/templates.tsv)
#   -o, --out-dir <dir>     Destination directory (default: cache/2025)
#   -j, --jurisdiction <j>  Filter by jurisdiction (repeatable, e.g. -j federal -j nc)
#   --check                 Verify existing files in <dir> without downloading
#   -h, --help              Show this help

###### Defaults and helpers

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)

MANIFESTS=""
OUT_DIR="cache/2025"
CHECK_ONLY=0
JURISDICTIONS=""

usage() {
    cat <<'EOF'
Usage: fetch-templates.sh [options]

Download and SHA-256-verify official blank PDF templates listed in one or more
takspaks template manifests (keeping official agency PDFs out of git).

Options:
  -m, --manifest <path>   Template manifest TSV (repeatable; default: all packs/2025/*/templates.tsv)
  -o, --out-dir <dir>     Destination directory (default: cache/2025)
  -j, --jurisdiction <j>  Limit to a jurisdiction (repeatable)
  --check                 Verify files in <dir> without downloading
  -h, --help              Show this help
EOF
}

sha256_file() {
    target="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -- "${target}" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -- "${target}" | awk '{print $1}'
    else
        printf 'fetch-templates: neither sha256sum nor shasum found\n' >&2
        return 1
    fi
}

matches_jurisdiction() {
    j="$1"
    if [ -z "${JURISDICTIONS}" ]; then
        return 0
    fi
    case " ${JURISDICTIONS} " in
        *" ${j} "*) return 0 ;;
        *)          return 1 ;;
    esac
}

###### Argument parsing

while [ $# -gt 0 ]; do
    case "$1" in
        -m|--manifest)
            if [ $# -lt 2 ]; then
                printf 'fetch-templates: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            if [ -z "${MANIFESTS}" ]; then
                MANIFESTS="$2"
            else
                MANIFESTS="${MANIFESTS}
$2"
            fi
            shift 2
            ;;
        -o|--out-dir)
            if [ $# -lt 2 ]; then
                printf 'fetch-templates: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            OUT_DIR="$2"
            shift 2
            ;;
        -j|--jurisdiction)
            if [ $# -lt 2 ]; then
                printf 'fetch-templates: %s requires an argument\n' "$1" >&2
                exit 2
            fi
            JURISDICTIONS="${JURISDICTIONS} $2"
            shift 2
            ;;
        --check)
            CHECK_ONLY=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'fetch-templates: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [ -z "${MANIFESTS}" ]; then
    for m in "${REPO_ROOT}"/packs/2025/*/templates.tsv; do
        if [ -f "${m}" ]; then
            if [ -z "${MANIFESTS}" ]; then
                MANIFESTS="${m}"
            else
                MANIFESTS="${MANIFESTS}
${m}"
            fi
        fi
    done
fi

###### Validation

if [ -z "${MANIFESTS}" ]; then
    printf 'fetch-templates: no manifests found\n' >&2
    exit 1
fi

if [ "${CHECK_ONLY}" -eq 0 ]; then
    if ! command -v curl >/dev/null 2>&1; then
        printf 'fetch-templates: curl is required to download templates\n' >&2
        exit 1
    fi
    if ! mkdir -p -- "${OUT_DIR}"; then
        printf 'fetch-templates: cannot create output directory: %s\n' "${OUT_DIR}" >&2
        exit 1
    fi
fi

###### Fetch and verify loop

TAB=$(printf '\t')
NL=$(printf '\n_')
NL=${NL%_}
OK_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0

process_manifest() {
    manifest_path="$1"
    if [ ! -f "${manifest_path}" ]; then
        printf 'fetch-templates: manifest not found: %s\n' "${manifest_path}" >&2
        FAIL_COUNT=$((FAIL_COUNT + 1))
        return 1
    fi

    while IFS="${TAB}" read -r juris form_id filename expected_sha url extra; do
        case "${juris}" in
            ""|\#*)
                continue
                ;;
        esac

        if [ -z "${form_id}" ] || [ -z "${filename}" ] || [ -z "${expected_sha}" ] || [ -z "${url}" ] || [ -n "${extra}" ]; then
            printf 'fetch-templates: malformed manifest row for "%s" in %s\n' "${juris}" "${manifest_path}" >&2
            FAIL_COUNT=$((FAIL_COUNT + 1))
            continue
        fi

        if ! matches_jurisdiction "${juris}"; then
            SKIP_COUNT=$((SKIP_COUNT + 1))
            continue
        fi

        dest="${OUT_DIR}/${filename}"

        if [ -f "${dest}" ]; then
            actual_sha=$(sha256_file "${dest}")
            if [ $? -ne 0 ]; then
                return 1
            fi
            if [ "${actual_sha}" = "${expected_sha}" ]; then
                printf 'OK      %s (%s %s)\n' "${dest}" "${juris}" "${form_id}"
                OK_COUNT=$((OK_COUNT + 1))
                continue
            fi
            if [ "${CHECK_ONLY}" -eq 1 ]; then
                printf 'MISMATCH %s: expected %s, got %s\n' "${dest}" "${expected_sha}" "${actual_sha}" >&2
                FAIL_COUNT=$((FAIL_COUNT + 1))
                continue
            fi
            printf 'STALE   %s (digest mismatch; re-fetching)\n' "${dest}"
        elif [ "${CHECK_ONLY}" -eq 1 ]; then
            printf 'MISSING %s (%s %s)\n' "${dest}" "${juris}" "${form_id}" >&2
            FAIL_COUNT=$((FAIL_COUNT + 1))
            continue
        fi

        tmp="${dest}.tmp.$$"
        printf 'FETCH   %s <- %s\n' "${dest}" "${url}"
        if ! curl -fsSL -o "${tmp}" -- "${url}"; then
            rm -f -- "${tmp}"
            printf 'ERROR   download failed for %s (%s)\n' "${filename}" "${url}" >&2
            FAIL_COUNT=$((FAIL_COUNT + 1))
            continue
        fi

        actual_sha=$(sha256_file "${tmp}")
        if [ $? -ne 0 ]; then
            rm -f -- "${tmp}"
            return 1
        fi

        if [ "${actual_sha}" != "${expected_sha}" ]; then
            rm -f -- "${tmp}"
            printf 'ERROR   SHA-256 mismatch for %s:\n' "${filename}" >&2
            printf '        expected: %s\n' "${expected_sha}" >&2
            printf '        actual:   %s\n' "${actual_sha}" >&2
            printf '        (official URL may have rolled to a new revision)\n' >&2
            FAIL_COUNT=$((FAIL_COUNT + 1))
            continue
        fi

        if ! mv -f -- "${tmp}" "${dest}"; then
            rm -f -- "${tmp}"
            printf 'ERROR   cannot move %s into place\n' "${dest}" >&2
            FAIL_COUNT=$((FAIL_COUNT + 1))
            continue
        fi

        printf 'OK      %s (%s %s)\n' "${dest}" "${juris}" "${form_id}"
        OK_COUNT=$((OK_COUNT + 1))
    done < "${manifest_path}"
}

OLD_IFS="${IFS}"
IFS="${NL}"
for m in ${MANIFESTS}; do
    IFS="${OLD_IFS}"
    process_manifest "${m}"
    if [ $? -ne 0 ] && [ "${FAIL_COUNT}" -eq 0 ]; then
        exit 1
    fi
    IFS="${NL}"
done
IFS="${OLD_IFS}"

printf 'Summary: %d verified, %d failed, %d skipped\n' "${OK_COUNT}" "${FAIL_COUNT}" "${SKIP_COUNT}"

if [ "${FAIL_COUNT}" -ne 0 ]; then
    exit 1
fi
exit 0
