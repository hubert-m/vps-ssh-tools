#!/usr/bin/env bash
# history — ostatnie N poleceń, numeracja jak w bashu
set -euo pipefail
cd "$(dirname "$0")/.."

hm_err() { echo "ERR: $*" >&2; }
hm_ok() { echo "OKMSG: $*"; }
hm_info() { echo "INFO: $*"; }
hm_help_topic() { echo "HELP"; }
_hm_cmd_help() { :; }
_hm_cmd_register() { :; }

# shellcheck disable=SC1091
source commands/history/main.sh

fail=0
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1" >&2; fail=1; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/hmtools-history.XXXXXX")"
export HISTORY_FILE="${TMP}/history"
export HISTORY_LIMIT=50
export HISTORY_FILE_MAX=5

i=1
while [[ "${i}" -le 7 ]]; do
  hm_history_append "cmd-${i}"
  i=$((i + 1))
done
# plik przycięty do 5 ostatnich: cmd-3 … cmd-7
lines="$(wc -l < "${HISTORY_FILE}" | tr -d '[:space:]')"
[[ "${lines}" == "5" ]] && ok "file-max" || bad "file-max got=${lines}"

out="$(cmd_history 2)"
# numery bezwzględne 4 i 5 (po przycięciu jest 5 linii)
printf '%s\n' "${out}" | grep -q '    4  cmd-6' && ok "num-4" || bad "num-4: ${out}"
printf '%s\n' "${out}" | grep -q '    5  cmd-7' && ok "num-5" || bad "num-5: ${out}"
printf '%s\n' "${out}" | grep -q 'cmd-5' && bad "history-2-too-much" || ok "history-2-tail"

out="$(cmd_history)"
nlines="$(printf '%s\n' "${out}" | grep -c 'cmd-' || true)"
[[ "${nlines}" == "5" ]] && ok "default-all-when-short" || bad "default-count ${nlines}"

# limit 2 przy dłuższym pliku
export HISTORY_FILE_MAX=100
: > "${HISTORY_FILE}"
i=1
while [[ "${i}" -le 60 ]]; do
  hm_history_append "row-${i}"
  i=$((i + 1))
done
export HISTORY_LIMIT=50
out="$(cmd_history)"
nlines="$(printf '%s\n' "${out}" | grep -c 'row-' || true)"
[[ "${nlines}" == "50" ]] && ok "default-50" || bad "default-50 got=${nlines}"
printf '%s\n' "${out}" | head -1 | grep -q '   11  row-11' && ok "default-starts-11" || bad "default-start: $(printf '%s\n' "${out}" | head -1)"
printf '%s\n' "${out}" | tail -1 | grep -q '   60  row-60' && ok "default-ends-60" || bad "default-end: $(printf '%s\n' "${out}" | tail -1)"

hm_history_delete 60
out="$(cmd_history 1)"
printf '%s\n' "${out}" | grep -q 'row-59' && ok "delete-last" || bad "delete-last: ${out}"
if hm_history_delete 999 >/dev/null 2>&1; then
  bad "delete-oor"
else
  ok "delete-oor"
fi

hm_history_clear >/dev/null
out="$(cmd_history)"
printf '%s\n' "${out}" | grep -q 'Brak poleceń' && ok "cleared" || bad "cleared: ${out}"

if cmd_history foo >/dev/null 2>&1; then
  bad "bad-arg"
else
  ok "bad-arg"
fi

rm -rf "${TMP}"
if [[ "${fail}" -ne 0 ]]; then
  echo "FAILED"
  exit 1
fi
echo "ALL OK"
exit 0
