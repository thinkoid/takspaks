#!/bin/sh
#
# verify-packs.sh - Full validation and reconciliation suite for takspaks.
#
# Usage:
#   ./tests/verify-packs.sh [--taks <path>] [--templates-dir <dir>]
#
# Options:
#   --taks <path>           Path to taks CLI binary (default: ../taks/build/cli/taks)
#   --templates-dir <dir>   Optional directory of cached 2025 PDFs for live pack build & fill checks
#   -h, --help              Show this help

###### Defaults and helpers

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)

TAKS_BIN="${TAKS_BIN:-${REPO_ROOT}/../taks/build/cli/taks}"
TEMPLATES_DIR=""

usage() {
    cat <<'EOF'
Usage: verify-packs.sh [--taks <path>] [--templates-dir <dir>]

Validate all jurisdiction packs, template manifests, golden tax reconciliations,
and .takspak build/sign/verify tooling.

Options:
  --taks <path>           Path to taks CLI binary (default: ../taks/build/cli/taks)
  --templates-dir <dir>   Optional dir of verified 2025 PDFs to also build/fill packs
  -h, --help              Show this help
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --taks)
            if [ $# -lt 2 ]; then
                printf 'verify-packs: --taks requires an argument\n' >&2
                exit 2
            fi
            TAKS_BIN="$2"
            shift 2
            ;;
        --templates-dir)
            if [ $# -lt 2 ]; then
                printf 'verify-packs: --templates-dir requires an argument\n' >&2
                exit 2
            fi
            TEMPLATES_DIR="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'verify-packs: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [ ! -x "${TAKS_BIN}" ]; then
    printf 'verify-packs: taks binary not executable: %s\n' "${TAKS_BIN}" >&2
    exit 1
fi

WORK=$(mktemp -d)
if [ $? -ne 0 ] || [ ! -d "${WORK}" ]; then
    printf 'verify-packs: mktemp -d failed\n' >&2
    exit 1
fi

cleanup() {
    rm -rf -- "${WORK}"
}
trap cleanup EXIT INT TERM

FAIL=0
PASS=0

pass() {
    printf 'PASS    %s\n' "$1"
    PASS=$((PASS + 1))
}

fail() {
    printf 'FAIL    %s\n' "$1" >&2
    FAIL=$((FAIL + 1))
}

SCHEMA_2025="${REPO_ROOT}/schemas/2025/us_individual.schema"
FED_RULES="${REPO_ROOT}/packs/2025/us_fed/rules/us_fed_2025.rules"
NC_RULES="${REPO_ROOT}/packs/2025/us_nc/rules/us_nc_2025.rules"

SCHEMA_2026="${REPO_ROOT}/schemas/2026/us_individual.schema"
FED_RULES_2026="${REPO_ROOT}/packs/2026/us_fed/rules/us_fed_2026.rules"
NC_RULES_2026="${REPO_ROOT}/packs/2026/us_nc/rules/us_nc_2026.rules"

###### 1. Static .formmap validation via taks --validate-map

if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
        --rules "${FED_RULES}" --rules "${NC_RULES}" \
        --validate-map "${REPO_ROOT}/packs/2025" > "${WORK}/val_maps.txt" 2>&1; then
    if grep -q "Validated 26 form maps: OK" "${WORK}/val_maps.txt"; then
        pass "static formmap validation (26 form maps)"
    else
        cat "${WORK}/val_maps.txt" >&2
        fail "unexpected --validate-map summary"
    fi
else
    cat "${WORK}/val_maps.txt" >&2
    fail "taks --validate-map packs/2025 failed"
fi

###### 2. Manifest vs .formmap template_sha256 parity per pack

TAB=$(printf '\t')
for pack_dir in "${REPO_ROOT}"/packs/2025/*; do
    pack_name=$(basename -- "${pack_dir}")
    : > "${WORK}/manifest_shas.txt"
    : > "${WORK}/map_shas.txt"

    while IFS="${TAB}" read -r juris form_id filename sha url extra; do
        case "${juris}" in
            ""|\#*) continue ;;
        esac
        printf '%s\n' "${sha}" >> "${WORK}/manifest_shas.txt"
    done < "${pack_dir}/templates.tsv"

    for fmap in "${pack_dir}"/maps/*.formmap; do
        sha=$(sed -n 's/^[[:space:]]*template_sha256[[:space:]]*"\([0-9a-fA-F]\{64\}\)";/\1/p' "${fmap}")
        if [ -z "${sha}" ]; then
            fail "${pack_name}: missing template_sha256 in $(basename -- "${fmap}")"
        else
            printf '%s\n' "${sha}" >> "${WORK}/map_shas.txt"
        fi
    done

    LC_ALL=C sort -u "${WORK}/manifest_shas.txt" > "${WORK}/manifest_shas.sorted"
    LC_ALL=C sort -u "${WORK}/map_shas.txt" > "${WORK}/map_shas.sorted"

    if diff -u "${WORK}/manifest_shas.sorted" "${WORK}/map_shas.sorted" >&2; then
        pass "${pack_name}: templates.tsv <-> .formmap SHA-256 parity"
    else
        fail "${pack_name}: templates.tsv / .formmap SHA-256 mismatch"
    fi
done

###### 3. Golden 2025 reconciliation fixtures

check_golden() {
    name="$1"
    facts_file="$2"
    expected_file="${REPO_ROOT}/tests/expected/${name}.txt"
    actual_file="${WORK}/${name}.actual.txt"

    if ! "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${facts_file}" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --all-forms > "${actual_file}" 2>"${WORK}/${name}.err"; then
        cat "${WORK}/${name}.err" >&2
        fail "eval ${name}"
        return 1
    fi

    if [ ! -f "${expected_file}" ]; then
        fail "missing golden output: ${expected_file}"
        return 1
    fi

    if diff -u "${expected_file}" "${actual_file}" >&2; then
        pass "reconciliation: ${name}"
    else
        fail "reconciliation mismatch: ${name}"
    fi
}

check_golden "single_w2_interest_2025" "${REPO_ROOT}/tests/fixtures/single_w2_interest_2025.facts"
check_golden "mfj_senior_qdcg_niit_2025" "${REPO_ROOT}/tests/fixtures/mfj_senior_qdcg_niit_2025.facts"
check_golden "cap_loss_carryover_2025" "${REPO_ROOT}/tests/fixtures/cap_loss_carryover_2025.facts"
check_golden "mfs_spouse_itemizes_2025" "${REPO_ROOT}/tests/fixtures/mfs_spouse_itemizes_2025.facts"
check_golden "nc_w2_2025" "${REPO_ROOT}/examples/nc_w2_2025/return.facts"
check_golden "brokerage_investor_2025" "${REPO_ROOT}/tests/fixtures/brokerage_investor_2025.facts"
check_golden "ftc_mfj_cap_2025" "${REPO_ROOT}/tests/fixtures/ftc_mfj_cap_2025.facts"
check_golden "sched1_adjustments_2025" "${REPO_ROOT}/tests/fixtures/sched1_adjustments_2025.facts"
check_golden "w2_medicare_excess_ss_2025" "${REPO_ROOT}/tests/fixtures/w2_medicare_excess_ss_2025.facts"
check_golden "mfj_addl_medicare_refund_2025" "${REPO_ROOT}/tests/fixtures/mfj_addl_medicare_refund_2025.facts"
check_golden "hsa_family_55_2025" "${REPO_ROOT}/tests/fixtures/hsa_family_55_2025.facts"
check_golden "hsa_nonqual_dist_2025" "${REPO_ROOT}/tests/fixtures/hsa_nonqual_dist_2025.facts"
check_golden "itemized_fed_nc_2025" "${REPO_ROOT}/tests/fixtures/itemized_fed_nc_2025.facts"
check_golden "salt_phaseout_high_income_2025" "${REPO_ROOT}/tests/fixtures/salt_phaseout_high_income_2025.facts"
check_golden "dependents_ctc_nc_child_2025" "${REPO_ROOT}/tests/fixtures/dependents_ctc_nc_child_2025.facts"
check_golden "dependents_actc_refundable_2025" "${REPO_ROOT}/tests/fixtures/dependents_actc_refundable_2025.facts"
check_golden "se_consult_qbi_2025" "${REPO_ROOT}/tests/fixtures/se_consult_qbi_2025.facts"
check_golden "w2_plus_se_ss_cap_2025" "${REPO_ROOT}/tests/fixtures/w2_plus_se_ss_cap_2025.facts"
check_golden "retirement_ssa_pub590a_2025" "${REPO_ROOT}/tests/fixtures/retirement_ssa_pub590a_2025.facts"
check_golden "sched1a_tips_ot_car_2025" "${REPO_ROOT}/tests/fixtures/sched1a_tips_ot_car_2025.facts"
check_golden "form1116_ftc_2025" "${REPO_ROOT}/tests/fixtures/form1116_ftc_2025.facts"
check_golden "amt_iso_6251_2025" "${REPO_ROOT}/tests/fixtures/amt_iso_6251_2025.facts"
check_golden "amt_mtc_8801_2025" "${REPO_ROOT}/tests/fixtures/amt_mtc_8801_2025.facts"
check_golden "rental_pal_8582_k1_2025" "${REPO_ROOT}/tests/fixtures/rental_pal_8582_k1_2025.facts"
check_golden "nc_part_year_pn_tc_2025" "${REPO_ROOT}/tests/fixtures/nc_part_year_pn_tc_2025.facts"

###### 3b. Golden 2026 reconciliation fixtures & year-isolation check

check_golden_2026() {
    name="$1"
    facts_file="$2"
    expected_file="${REPO_ROOT}/tests/expected/${name}.txt"
    actual_file="${WORK}/${name}.actual.txt"

    if ! "${TAKS_BIN}" --schema "${SCHEMA_2026}" \
            --facts "${facts_file}" \
            --rules "${FED_RULES_2026}" --rules "${NC_RULES_2026}" \
            --all-forms > "${actual_file}" 2>"${WORK}/${name}.err"; then
        cat "${WORK}/${name}.err" >&2
        fail "eval ${name}"
        return 1
    fi

    if [ ! -f "${expected_file}" ]; then
        fail "missing golden output: ${expected_file}"
        return 1
    fi

    if diff -u "${expected_file}" "${actual_file}" >&2; then
        pass "reconciliation: ${name}"
    else
        fail "reconciliation mismatch: ${name}"
    fi
}

check_golden_2026 "nc_w2_2026" "${REPO_ROOT}/tests/fixtures/nc_w2_2026.facts"
check_golden_2026 "amt_salt_2026" "${REPO_ROOT}/tests/fixtures/amt_salt_2026.facts"
check_golden_2026 "sec68_itemized_2026" "${REPO_ROOT}/tests/fixtures/sec68_itemized_2026.facts"
check_golden_2026 "ira_phaseout_qbi_2026" "${REPO_ROOT}/tests/fixtures/ira_phaseout_qbi_2026.facts"

if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
        --facts "${REPO_ROOT}/tests/fixtures/nc_w2_2026.facts" \
        --rules "${FED_RULES}" > "${WORK}/yr_mismatch.out" 2>"${WORK}/yr_mismatch.err"; then
    fail "2026 facts evaluated against 2025 rules should have failed"
else
    pass "tax-year isolation: rejects 2026 facts against 2025 rules"
fi

###### 4. Fail-fast boundary checks (Direct FTC & single-employer SS overwithholding)

for ff in ftc_single_over_2025 ftc_mfj_over_2025; do
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/${ff}.facts" \
            --rules "${FED_RULES}" > "${WORK}/${ff}.out" 2>"${WORK}/${ff}.err"; then
        fail "${ff} should have failed fast"
    elif grep -q "Form 1116" "${WORK}/${ff}.err"; then
        pass "fail-fast: ${ff}"
    else
        cat "${WORK}/${ff}.err" >&2
        fail "${ff} failed without Form 1116 diagnostic"
    fi
done

if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
        --facts "${REPO_ROOT}/tests/fixtures/ss_single_employer_over_2025.facts" \
        --rules "${FED_RULES}" > "${WORK}/ss_over.out" 2>"${WORK}/ss_over.err"; then
    fail "ss_single_employer_over_2025 should have failed fast"
elif grep -q "Form 843" "${WORK}/ss_over.err"; then
    pass "fail-fast: ss_single_employer_over_2025"
else
    cat "${WORK}/ss_over.err" >&2
    fail "ss_single_employer_over_2025 failed without Form 843 diagnostic"
fi

if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
        --facts "${REPO_ROOT}/tests/fixtures/hsa_excess_over_2025.facts" \
        --rules "${FED_RULES}" > "${WORK}/hsa_over.out" 2>"${WORK}/hsa_over.err"; then
    fail "hsa_excess_over_2025 should have failed fast"
elif grep -q "Form 5329" "${WORK}/hsa_over.err"; then
    pass "fail-fast: hsa_excess_over_2025"
else
    cat "${WORK}/hsa_over.err" >&2
    fail "hsa_excess_over_2025 failed without Form 5329 diagnostic"
fi

if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
        --facts "${REPO_ROOT}/tests/fixtures/qbi_over_threshold_2025.facts" \
        --rules "${FED_RULES}" > "${WORK}/qbi_over.out" 2>"${WORK}/qbi_over.err"; then
    fail "qbi_over_threshold_2025 should have failed fast"
elif grep -q "Form 8995-A" "${WORK}/qbi_over.err"; then
    pass "fail-fast: qbi_over_threshold_2025"
else
    cat "${WORK}/qbi_over.err" >&2
    fail "qbi_over_threshold_2025 failed without Form 8995-A diagnostic"
fi

if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
        --facts "${REPO_ROOT}/tests/fixtures/f1099r_early_code1_2025.facts" \
        --rules "${FED_RULES}" > "${WORK}/f1099r_early.out" 2>"${WORK}/f1099r_early.err"; then
    fail "f1099r_early_code1_2025 should have failed fast"
elif grep -q "Form 5329" "${WORK}/f1099r_early.err"; then
    pass "fail-fast: f1099r_early_code1_2025"
else
    cat "${WORK}/f1099r_early.err" >&2
    fail "f1099r_early_code1_2025 failed without Form 5329 diagnostic"
fi

###### 5. tools/fetch-templates.sh --check offline verification

FAKE_TMPL="${WORK}/fake_templates"
mkdir -p "${FAKE_TMPL}"
printf 'synthetic pdf bytes\n' > "${FAKE_TMPL}/sample.pdf"
SAMPLE_SHA=$(sha256sum -- "${FAKE_TMPL}/sample.pdf" | awk '{print $1}')

cat > "${WORK}/sample_manifest.tsv" <<EOF
# Synthetic offline test manifest
federal${TAB}1040${TAB}sample.pdf${TAB}${SAMPLE_SHA}${TAB}https://example.invalid/sample.pdf
EOF

if "${REPO_ROOT}/tools/fetch-templates.sh" -m "${WORK}/sample_manifest.tsv" -o "${FAKE_TMPL}" --check >/dev/null 2>&1; then
    pass "fetch-templates.sh --check valid"
else
    fail "fetch-templates.sh --check valid failed"
fi

printf 'tampered\n' > "${FAKE_TMPL}/sample.pdf"
if "${REPO_ROOT}/tools/fetch-templates.sh" -m "${WORK}/sample_manifest.tsv" -o "${FAKE_TMPL}" --check >/dev/null 2>&1; then
    fail "fetch-templates.sh --check accepted tampered file"
else
    pass "fetch-templates.sh --check rejects tamper"
fi

rm -f -- "${FAKE_TMPL}/sample.pdf"
if "${REPO_ROOT}/tools/fetch-templates.sh" -m "${WORK}/sample_manifest.tsv" -o "${FAKE_TMPL}" --check >/dev/null 2>&1; then
    fail "fetch-templates.sh --check accepted missing file"
else
    pass "fetch-templates.sh --check rejects missing"
fi

###### 6. build-pack.sh + verify-pack.sh Ed25519 sign/verify & tamper rejection

SYN_PACK="${WORK}/syn_pack"
SYN_TMPL="${WORK}/syn_tmpl"
SYN_DIST="${WORK}/syn_dist"
mkdir -p "${SYN_PACK}/rules" "${SYN_PACK}/maps" "${SYN_TMPL}" "${SYN_DIST}"

printf '%%PDF-1.4\nsynthetic\n' > "${SYN_TMPL}/syn.pdf"
SYN_SHA=$(sha256sum -- "${SYN_TMPL}/syn.pdf" | awk '{print $1}')

cat > "${SYN_PACK}/pack.tsv" <<EOF
format${TAB}1
id${TAB}syn_test-2025
jurisdiction${TAB}syn
tax_year${TAB}2025
revision${TAB}1
engine_min${TAB}0.1.0
schema${TAB}schemas/us_individual.schema
provides_schema${TAB}yes
rules${TAB}rules/syn.rules
EOF
printf '# synthetic\n' > "${SYN_PACK}/rules/syn.rules"
printf '# synthetic\n' > "${SYN_PACK}/maps/syn.formmap"
printf 'syn%sF1%ssyn.pdf%s%s%shttps://example.invalid/syn.pdf\n' \
    "${TAB}" "${TAB}" "${TAB}" "${SYN_SHA}" "${TAB}" > "${SYN_PACK}/templates.tsv"

openssl genpkey -algorithm ED25519 -out "${WORK}/ephem.key" >/dev/null 2>&1
openssl pkey -in "${WORK}/ephem.key" -pubout -out "${WORK}/ephem.pub" >/dev/null 2>&1
openssl genpkey -algorithm ED25519 -out "${WORK}/wrong.key" >/dev/null 2>&1
openssl pkey -in "${WORK}/wrong.key" -pubout -out "${WORK}/wrong.pub" >/dev/null 2>&1

PAK="${SYN_DIST}/syn_test-2025-r1.takspak"
if "${REPO_ROOT}/tools/build-pack.sh" \
        --pack "${SYN_PACK}" \
        --templates-dir "${SYN_TMPL}" \
        --key "${WORK}/ephem.key" \
        --out-dir "${SYN_DIST}" >/dev/null && [ -f "${PAK}" ]; then
    pass "build-pack.sh signed archive"

    if "${REPO_ROOT}/tools/verify-pack.sh" --pack "${PAK}" --pubkey "${WORK}/ephem.pub" >/dev/null; then
        pass "verify-pack.sh accepts valid Ed25519 archive"
    else
        fail "verify-pack.sh rejected valid Ed25519 archive"
    fi

    if "${REPO_ROOT}/tools/verify-pack.sh" --pack "${PAK}" --pubkey "${WORK}/wrong.pub" >/dev/null 2>"${WORK}/wrong_key.err"; then
        fail "verify-pack.sh accepted wrong public key"
    elif grep -q "Ed25519 signature verification FAILED" "${WORK}/wrong_key.err"; then
        pass "verify-pack.sh rejects wrong public key"
    else
        cat "${WORK}/wrong_key.err" >&2
        fail "verify-pack.sh failed wrong-key check without signature diagnostic"
    fi

    # Inject an unlisted file into a copy of the archive; verifier must reject it.
    printf 'sneaky\n' > "${WORK}/evil.txt"
    if cp -- "${PAK}" "${WORK}/injected.takspak" && \
       (cd "${WORK}" && zip -q "${WORK}/injected.takspak" evil.txt); then
        if "${REPO_ROOT}/tools/verify-pack.sh" --pack "${WORK}/injected.takspak" --pubkey "${WORK}/ephem.pub" >/dev/null 2>"${WORK}/injected.err"; then
            fail "verify-pack.sh accepted archive with unlisted member"
        elif grep -q "archive file set does not match MANIFEST.sha256" "${WORK}/injected.err"; then
            pass "verify-pack.sh rejects unlisted member"
        else
            cat "${WORK}/injected.err" >&2
            fail "verify-pack.sh failed unlisted-member check without manifest-set diagnostic"
        fi
    else
        fail "could not build injected archive for unlisted-member test"
    fi

    # Tamper with a signed member; verifier must reject it.
    mkdir -p "${WORK}/rules"
    printf '# tampered\n' > "${WORK}/rules/syn.rules"
    if cp -- "${PAK}" "${WORK}/tampered.takspak" && \
       (cd "${WORK}" && zip -q "${WORK}/tampered.takspak" rules/syn.rules); then
        if "${REPO_ROOT}/tools/verify-pack.sh" --pack "${WORK}/tampered.takspak" --pubkey "${WORK}/ephem.pub" >/dev/null 2>"${WORK}/tampered.err"; then
            fail "verify-pack.sh accepted tampered member"
        elif grep -q "SHA-256 mismatch" "${WORK}/tampered.err"; then
            pass "verify-pack.sh rejects tampered member"
        else
            cat "${WORK}/tampered.err" >&2
            fail "verify-pack.sh failed tamper check without SHA-256 diagnostic"
        fi
    else
        fail "could not build tampered archive for tamper test"
    fi
else
    fail "build-pack.sh signed archive failed (skipping dependent verify-pack.sh checks)"
fi

###### 7. Optional live 2025 template & pack build + PDF fill checks

if [ -n "${TEMPLATES_DIR}" ] && [ -d "${TEMPLATES_DIR}" ]; then
    if "${REPO_ROOT}/tools/fetch-templates.sh" -o "${TEMPLATES_DIR}" --check >/dev/null; then
        pass "live 2025 templates SHA-256 check"
    else
        fail "live 2025 templates SHA-256 check failed"
    fi

    LIVE_DIST="${WORK}/live_dist"
    mkdir -p "${LIVE_DIST}"
    for p in us_fed us_nc; do
        if "${REPO_ROOT}/tools/build-pack.sh" \
                --pack "${REPO_ROOT}/packs/2025/${p}" \
                --templates-dir "${TEMPLATES_DIR}" \
                --key "${WORK}/ephem.key" \
                --out-dir "${LIVE_DIST}" >/dev/null && \
           "${REPO_ROOT}/tools/verify-pack.sh" \
                --pack "${LIVE_DIST}/${p}-2025-r1.takspak" \
                --pubkey "${WORK}/ephem.pub" >/dev/null; then
            pass "live build + verify: ${p}-2025-r1.takspak"
        else
            fail "live build + verify: ${p}-2025-r1.takspak"
        fi
    done

    PDF_OUT="${WORK}/packet_2025"
    mkdir -p "${PDF_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/brokerage_investor_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${PDF_OUT}" \
            --flatten >/dev/null 2>"${WORK}/fill.err"; then
        FILLED_COUNT=$(find "${PDF_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${FILLED_COUNT}" -eq 9 ]; then
            pass "live PDF packet fill (brokerage_investor_2025 -> 9 PDFs)"
        else
            fail "expected 9 filled PDFs, got ${FILLED_COUNT}"
        fi
    else
        cat "${WORK}/fill.err" >&2
        fail "live PDF packet fill failed"
    fi

    # Verify live PDF fill for Schedule 1 (sched1_adjustments_2025 -> 3 PDFs: 1040, Schedule 1, D-400)
    # and Form 8959 + Schedule 2 + Schedule 3 Part II (w2_medicare_excess_ss_2025 -> 5 PDFs).
    S1_OUT="${WORK}/packet_s1_2025"
    mkdir -p "${S1_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/sched1_adjustments_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${S1_OUT}" \
            --flatten >/dev/null 2>"${WORK}/s1_fill.err"; then
        S1_COUNT=$(find "${S1_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${S1_COUNT}" -eq 3 ]; then
            pass "live PDF packet fill (sched1_adjustments_2025 -> 3 PDFs)"
        else
            fail "expected 3 filled PDFs for sched1_adjustments_2025, got ${S1_COUNT}"
        fi
    else
        cat "${WORK}/s1_fill.err" >&2
        fail "live PDF packet fill failed for sched1_adjustments_2025"
    fi

    W2M_OUT="${WORK}/packet_w2m_2025"
    mkdir -p "${W2M_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/w2_medicare_excess_ss_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${W2M_OUT}" \
            --flatten >/dev/null 2>"${WORK}/w2m_fill.err"; then
        W2M_COUNT=$(find "${W2M_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${W2M_COUNT}" -eq 5 ]; then
            pass "live PDF packet fill (w2_medicare_excess_ss_2025 -> 5 PDFs)"
        else
            fail "expected 5 filled PDFs for w2_medicare_excess_ss_2025, got ${W2M_COUNT}"
        fi
    else
        cat "${WORK}/w2m_fill.err" >&2
        fail "live PDF packet fill failed for w2_medicare_excess_ss_2025"
    fi

    HSA_OUT="${WORK}/packet_hsa_2025"
    mkdir -p "${HSA_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/hsa_nonqual_dist_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${HSA_OUT}" \
            --flatten >/dev/null 2>"${WORK}/hsa_fill.err"; then
        HSA_COUNT=$(find "${HSA_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${HSA_COUNT}" -eq 5 ]; then
            pass "live PDF packet fill (hsa_nonqual_dist_2025 -> 5 PDFs)"
        else
            fail "expected 5 filled PDFs for hsa_nonqual_dist_2025, got ${HSA_COUNT}"
        fi
    else
        cat "${WORK}/hsa_fill.err" >&2
        fail "live PDF packet fill failed for hsa_nonqual_dist_2025"
    fi

    ITEM_OUT="${WORK}/packet_itemized_2025"
    mkdir -p "${ITEM_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/itemized_fed_nc_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${ITEM_OUT}" \
            --flatten >/dev/null 2>"${WORK}/item_fill.err"; then
        ITEM_COUNT=$(find "${ITEM_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${ITEM_COUNT}" -eq 4 ]; then
            pass "live PDF packet fill (itemized_fed_nc_2025 -> 4 PDFs)"
        else
            fail "expected 4 filled PDFs for itemized_fed_nc_2025, got ${ITEM_COUNT}"
        fi
    else
        cat "${WORK}/item_fill.err" >&2
        fail "live PDF packet fill failed for itemized_fed_nc_2025"
    fi

    DEP_OUT="${WORK}/packet_dep_2025"
    mkdir -p "${DEP_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/dependents_actc_refundable_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${DEP_OUT}" \
            --flatten >/dev/null 2>"${WORK}/dep_fill.err"; then
        DEP_COUNT=$(find "${DEP_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${DEP_COUNT}" -eq 3 ]; then
            pass "live PDF packet fill (dependents_actc_refundable_2025 -> 3 PDFs)"
        else
            fail "expected 3 filled PDFs for dependents_actc_refundable_2025, got ${DEP_COUNT}"
        fi
    else
        cat "${WORK}/dep_fill.err" >&2
        fail "live PDF packet fill failed for dependents_actc_refundable_2025"
    fi

    SE_OUT="${WORK}/packet_se_2025"
    mkdir -p "${SE_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/se_consult_qbi_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${SE_OUT}" \
            --flatten >/dev/null 2>"${WORK}/se_fill.err"; then
        SE_COUNT=$(find "${SE_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${SE_COUNT}" -eq 7 ]; then
            pass "live PDF packet fill (se_consult_qbi_2025 -> 7 PDFs)"
        else
            fail "expected 7 filled PDFs for se_consult_qbi_2025, got ${SE_COUNT}"
        fi
    else
        cat "${WORK}/se_fill.err" >&2
        fail "live PDF packet fill failed for se_consult_qbi_2025"
    fi

    W2SE_OUT="${WORK}/packet_w2se_2025"
    mkdir -p "${W2SE_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/w2_plus_se_ss_cap_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${W2SE_OUT}" \
            --flatten >/dev/null 2>"${WORK}/w2se_fill.err"; then
        W2SE_COUNT=$(find "${W2SE_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${W2SE_COUNT}" -eq 10 ]; then
            pass "live PDF packet fill (w2_plus_se_ss_cap_2025 -> 10 PDFs)"
        else
            fail "expected 10 filled PDFs for w2_plus_se_ss_cap_2025, got ${W2SE_COUNT}"
        fi
    else
        cat "${WORK}/w2se_fill.err" >&2
        fail "live PDF packet fill failed for w2_plus_se_ss_cap_2025"
    fi

    RET_OUT="${WORK}/packet_ret_2025"
    mkdir -p "${RET_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/retirement_ssa_pub590a_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${RET_OUT}" \
            --flatten >/dev/null 2>"${WORK}/ret_fill.err"; then
        RET_COUNT=$(find "${RET_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${RET_COUNT}" -eq 5 ]; then
            pass "live PDF packet fill (retirement_ssa_pub590a_2025 -> 5 PDFs)"
        else
            fail "expected 5 filled PDFs for retirement_ssa_pub590a_2025, got ${RET_COUNT}"
        fi
    else
        cat "${WORK}/ret_fill.err" >&2
        fail "live PDF packet fill failed for retirement_ssa_pub590a_2025"
    fi

    S1A_OUT="${WORK}/packet_s1a_2025"
    mkdir -p "${S1A_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/sched1a_tips_ot_car_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${S1A_OUT}" \
            --flatten >/dev/null 2>"${WORK}/s1a_fill.err"; then
        S1A_COUNT=$(find "${S1A_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${S1A_COUNT}" -eq 3 ]; then
            pass "live PDF packet fill (sched1a_tips_ot_car_2025 -> 3 PDFs)"
        else
            fail "expected 3 filled PDFs for sched1a_tips_ot_car_2025, got ${S1A_COUNT}"
        fi
    else
        cat "${WORK}/s1a_fill.err" >&2
        fail "live PDF packet fill failed for sched1a_tips_ot_car_2025"
    fi

    F1116_OUT="${WORK}/packet_1116_2025"
    mkdir -p "${F1116_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/form1116_ftc_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${F1116_OUT}" \
            --flatten >/dev/null 2>"${WORK}/f1116_fill.err"; then
        F1116_COUNT=$(find "${F1116_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${F1116_COUNT}" -eq 6 ]; then
            pass "live PDF packet fill (form1116_ftc_2025 -> 6 PDFs)"
        else
            fail "expected 6 filled PDFs for form1116_ftc_2025, got ${F1116_COUNT}"
        fi
    else
        cat "${WORK}/f1116_fill.err" >&2
        fail "live PDF packet fill failed for form1116_ftc_2025"
    fi

    AMT_OUT="${WORK}/packet_amt_2025"
    mkdir -p "${AMT_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/amt_iso_6251_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${AMT_OUT}" \
            --flatten >/dev/null 2>"${WORK}/amt_fill.err"; then
        AMT_COUNT=$(find "${AMT_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${AMT_COUNT}" -eq 5 ]; then
            pass "live PDF packet fill (amt_iso_6251_2025 -> 5 PDFs)"
        else
            fail "expected 5 filled PDFs for amt_iso_6251_2025, got ${AMT_COUNT}"
        fi
    else
        cat "${WORK}/amt_fill.err" >&2
        fail "live PDF packet fill failed for amt_iso_6251_2025"
    fi

    MTC_OUT="${WORK}/packet_mtc_2025"
    mkdir -p "${MTC_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/amt_mtc_8801_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${MTC_OUT}" \
            --flatten >/dev/null 2>"${WORK}/mtc_fill.err"; then
        MTC_COUNT=$(find "${MTC_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${MTC_COUNT}" -eq 7 ]; then
            pass "live PDF packet fill (amt_mtc_8801_2025 -> 7 PDFs)"
        else
            fail "expected 7 filled PDFs for amt_mtc_8801_2025, got ${MTC_COUNT}"
        fi
    else
        cat "${WORK}/mtc_fill.err" >&2
        fail "live PDF packet fill failed for amt_mtc_8801_2025"
    fi

    PAL_OUT="${WORK}/packet_pal_2025"
    mkdir -p "${PAL_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/rental_pal_8582_k1_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${PAL_OUT}" \
            --flatten >/dev/null 2>"${WORK}/pal_fill.err"; then
        PAL_COUNT=$(find "${PAL_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${PAL_COUNT}" -eq 5 ]; then
            pass "live PDF packet fill (rental_pal_8582_k1_2025 -> 5 PDFs)"
        else
            fail "expected 5 filled PDFs for rental_pal_8582_k1_2025, got ${PAL_COUNT}"
        fi
    else
        cat "${WORK}/pal_fill.err" >&2
        fail "live PDF packet fill failed for rental_pal_8582_k1_2025"
    fi

    PNTC_OUT="${WORK}/packet_pntc_2025"
    mkdir -p "${PNTC_OUT}"
    if "${TAKS_BIN}" --schema "${SCHEMA_2025}" \
            --facts "${REPO_ROOT}/tests/fixtures/nc_part_year_pn_tc_2025.facts" \
            --rules "${FED_RULES}" --rules "${NC_RULES}" \
            --maps-dir "${REPO_ROOT}/packs/2025" \
            --templates-dir "${TEMPLATES_DIR}" \
            --out-dir "${PNTC_OUT}" \
            --flatten >/dev/null 2>"${WORK}/pntc_fill.err"; then
        PNTC_COUNT=$(find "${PNTC_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${PNTC_COUNT}" -eq 6 ]; then
            pass "live PDF packet fill (nc_part_year_pn_tc_2025 -> 6 PDFs)"
        else
            fail "expected 6 filled PDFs for nc_part_year_pn_tc_2025, got ${PNTC_COUNT}"
        fi
    else
        cat "${WORK}/pntc_fill.err" >&2
        fail "live PDF packet fill failed for nc_part_year_pn_tc_2025"
    fi

    # Verify native taks CLI --verify-pack and direct --pack evaluation + 9-PDF fill (reverse order!).
    PACK_PDF_OUT="${WORK}/pack_packet_2025"
    mkdir -p "${PACK_PDF_OUT}"
    if "${TAKS_BIN}" --verify-pack "${LIVE_DIST}/us_fed-2025-r1.takspak" \
            --pack-pubkey "${WORK}/ephem.pub" >/dev/null 2>&1 && \
       "${TAKS_BIN}" --verify-pack "${LIVE_DIST}/us_nc-2025-r1.takspak" \
            --pack-pubkey "${WORK}/ephem.pub" >/dev/null 2>&1 && \
       "${TAKS_BIN}" \
            --pack "${LIVE_DIST}/us_nc-2025-r1.takspak" \
            --pack "${LIVE_DIST}/us_fed-2025-r1.takspak" \
            --pack-pubkey "${WORK}/ephem.pub" \
            --facts "${REPO_ROOT}/tests/fixtures/brokerage_investor_2025.facts" \
            --out-dir "${PACK_PDF_OUT}" \
            --flatten >/dev/null 2>"${WORK}/pack_fill.err"; then
        PACK_FILLED=$(find "${PACK_PDF_OUT}" -maxdepth 1 -name '*.pdf' | wc -l | awk '{print $1}')
        if [ "${PACK_FILLED}" -eq 9 ]; then
            pass "taks CLI --pack end-to-end (reverse order -> Ed25519 + 9 PDFs)"
        else
            fail "taks CLI --pack expected 9 filled PDFs, got ${PACK_FILLED}"
        fi
    else
        cat "${WORK}/pack_fill.err" >&2
        fail "taks CLI --pack end-to-end failed"
    fi
fi

printf 'Summary: %d passed, %d failed\n' "${PASS}" "${FAIL}"
if [ "${FAIL}" -ne 0 ]; then
    exit 1
fi
exit 0
