#!/usr/bin/env bash
# Regresja: hm_disk_top_entries + heavy walk (małe drzewo w TMP)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

hm_err() { echo "ERR: $*" >&2; }
hm_ok() { :; }
hm_info() { :; }
hm_warn() { :; }
hm_have_cmd() { command -v "$1" >/dev/null 2>&1; }
hm_status_line() { :; }
hm_status_clear() { :; }
hm_human_size() {
  local bytes="${1:-0}"
  awk -v b="${bytes}" 'BEGIN {
    split("B KB MB GB TB PB", u, " ");
    i=1;
    while (b >= 1024 && i < 6) { b/=1024; i++ }
    if (i==1) printf "%d %s", b, u[i];
    else printf "%.2f %s", b, u[i];
  }'
}
C_BOLD=""; C_RESET=""; C_DIM=""

# shellcheck disable=SC1091
# źródłujemy funkcje przez wycięcie — main rejestruje komendę; ładujemy ręcznie
# Najprościej: source z stubem _hm_cmd_*
_hm_cmd_help() { :; }
_hm_cmd_register() { :; }
# shellcheck disable=SC1091
source "${ROOT}/commands/disk/main.sh"

fail=0
TMP="$(mktemp -d "${TMPDIR:-/tmp}/hmtools-disk-heavy.XXXXXX")"
mkdir -p "${TMP}/a/sub" "${TMP}/b" "${TMP}/c"
# rozmiary: a największy (3 pliki), b średni, c mały
dd if=/dev/zero of="${TMP}/a/big1" bs=1024 count=30 status=none 2>/dev/null || \
  head -c 30720 /dev/zero > "${TMP}/a/big1"
dd if=/dev/zero of="${TMP}/a/big2" bs=1024 count=20 status=none 2>/dev/null || \
  head -c 20480 /dev/zero > "${TMP}/a/big2"
dd if=/dev/zero of="${TMP}/a/sub/x" bs=1024 count=10 status=none 2>/dev/null || \
  head -c 10240 /dev/zero > "${TMP}/a/sub/x"
dd if=/dev/zero of="${TMP}/b/m" bs=1024 count=15 status=none 2>/dev/null || \
  head -c 15360 /dev/zero > "${TMP}/b/m"
echo small > "${TMP}/c/s"

# top 2 w TMP — oczekujemy a i b (lub a i plik)
mapfile -t tops < <(hm_disk_top_entries "${TMP}" 2)
if [[ "${#tops[@]}" -ge 1 && "${tops[0]}" == *$'\t'*/a ]]; then
  echo "OK   top1 = …/a"
else
  echo "FAIL top1 expected …/a got='${tops[0]:-}'"
  fail=1
fi
if [[ "${#tops[@]}" -ge 2 ]]; then
  echo "OK   top2 obecny (${tops[1]%%$'\t'*})"
else
  echo "FAIL brak top2"
  fail=1
fi

# walk count=2 deep=2 nie powinien crashować
out="$(hm_disk_heavy_walk "${TMP}" 2 2 1 2>&1 || true)"
if [[ -n "${out}" ]]; then
  echo "OK   heavy_walk wygenerował output"
else
  echo "FAIL heavy_walk pusty"
  fail=1
fi
if printf '%s' "${out}" | grep -q '/a'; then
  echo "OK   walk zawiera /a"
else
  echo "FAIL walk bez /a: ${out}"
  fail=1
fi

# human size — format jak mysql (KB/MB/GB)
h="$(hm_disk_human_size 1024)"
if [[ "${h}" == "1.00 KB" ]]; then
  echo "OK   human_size(1024)=${h}"
else
  echo "FAIL human_size got='${h}' want='1.00 KB'"
  fail=1
fi

# Kontekst serwisu: --heavy tylko w HOME domeny (nie od /)
SITE="${TMP}/homes/shop.example"
mkdir -p "${SITE}/public_html" "${SITE}/logs" "${TMP}/homes/other.example"
dd if=/dev/zero of="${SITE}/public_html/big.bin" bs=1024 count=40 status=none 2>/dev/null || \
  head -c 40960 /dev/zero > "${SITE}/public_html/big.bin"
echo tiny > "${TMP}/homes/other.example/x"
export HM_SITE_DOMAIN=shop.example
export HM_SITE_ROOT="${SITE}"
hm_print_du_depth() { :; }
hm_format_size_from_path() { echo "0 B"; }
hout="$(hm_disk_section_heavy 2 2 2>&1 || true)"
if printf '%s' "${hout}" | grep -q 'shop.example' && printf '%s' "${hout}" | grep -q 'public_html\|big.bin\|logs'; then
  echo "OK   site-heavy scoped"
else
  echo "FAIL site-heavy: ${hout}"
  fail=1
fi
if printf '%s' "${hout}" | grep -q 'other.example'; then
  echo "FAIL site-heavy wyciekł do other.example"
  fail=1
else
  echo "OK   site-heavy bez other"
fi
unset HM_SITE_DOMAIN HM_SITE_ROOT

# -p: start od podanego katalogu, nie od / i nie od HOME serwisu
export HM_SITE_DOMAIN=shop.example
export HM_SITE_ROOT="${SITE}"
pout="$(cmd_disk --heavy -p "${SITE}/public_html" --count 2 --deep 1 2>&1 || true)"
if printf '%s' "${pout}" | grep -q "${SITE}/public_html" && printf '%s' "${pout}" | grep -q 'big.bin'; then
  echo "OK   heavy -p start"
else
  echo "FAIL heavy -p: ${pout}"
  fail=1
fi
if printf '%s' "${pout}" | grep -q '/logs'; then
  echo "FAIL heavy -p wyszedł poza public_html (logs)"
  fail=1
else
  echo "OK   heavy -p bez logs"
fi
unset HM_SITE_DOMAIN HM_SITE_ROOT

if cmd_disk -p "${SITE}/public_html" >/dev/null 2>&1; then
  echo "FAIL -p bez --heavy przeszło"
  fail=1
else
  echo "OK   -p wymaga --heavy"
fi
if cmd_disk --heavy -p "${TMP}/no-such-dir" >/dev/null 2>&1; then
  echo "FAIL -p nieistniejący katalog przeszedł"
  fail=1
else
  echo "OK   -p brak katalogu"
fi

rm -rf "${TMP}"

if [[ "${fail}" -ne 0 ]]; then
  echo "FAILED"
  exit 1
fi
echo "ALL PASSED"
