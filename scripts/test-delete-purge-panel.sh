#!/usr/bin/env bash
# webs purge-panel: DELETE wpisu CyberPanel bez katalogu strony; błąd SQL nie ucina kolejnych DELETE.
set -euo pipefail
cd "$(dirname "$0")/.."
export HMTOOLS_ROOT="$PWD" HMTOOLS_TEST=1

# shellcheck disable=SC1091
source lib/common/ui.sh
hm_file_log_ui() { :; }
hm_file_log() { :; }
hm_detect_all() { PANEL=cyberpanel; }
hm_discover_sites() { :; }
hm_clear_site_context() { echo "CLEARED"; }

# shellcheck disable=SC1091
source commands/delete-site/delete.sh

fail=0
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1" >&2; fail=1; }

LOG="$(mktemp)"
GONE=0
FAIL_WEB=0
hm_mysql_exec() {
  local sql="${3:-}"
  printf '%s\n' "${sql}" >> "${LOG}"
  case "${sql}" in
    *KEY_COLUMN_USAGE*)
      printf 'databases_databases\twebsite_id\n'
      ;;
    *information_schema.COLUMNS*)
      printf '1\n'
      ;;
    *'SELECT id, domain FROM websiteFunctions_websites'*)
      [[ "${GONE}" == "1" ]] && return 0
      printf '42\tmaster-crm.justhoryzon.pl\n'
      ;;
    *'SELECT id FROM websiteFunctions_websites'*)
      printf '42\n'
      ;;
    *'SELECT id FROM `databases_databases`'*)
      return 0
      ;;
    *'DELETE FROM websiteFunctions_websites WHERE domain'*)
      if [[ "${FAIL_WEB}" == "1" ]]; then
        echo "Cannot delete or update a parent row: a foreign key constraint fails" >&2
        return 1
      fi
      GONE=1
      return 0
      ;;
    *DELETE*)
      return 0
      ;;
    *)
      return 0
      ;;
  esac
}

: > "${LOG}"
GONE=0
FAIL_WEB=0
if hm_cyberpanel_purge_website master-crm.justhoryzon.pl --yes >/tmp/hm-purge-ok.out; then
  ok purge-rc0
else
  bad purge-rc0
fi
grep -q 'DELETE FROM `databases_databases` WHERE `website_id` = 42' "${LOG}" && ok purge-fk-child || bad purge-fk-child
grep -q 'DELETE FROM websiteFunctions_websites WHERE domain' "${LOG}" && ok purge-website || bad purge-website
grep -q 'Brak wiersza' /tmp/hm-purge-ok.out && ok purge-gone || bad purge-gone

: > "${LOG}"
GONE=0
FAIL_WEB=1
rc=0
hm_cyberpanel_purge_website master-crm.justhoryzon.pl --yes >/tmp/hm-purge-fail.out 2>/tmp/hm-purge-fail.err || rc=$?
[[ "${rc}" -ne 0 ]] && ok fail-rc || bad fail-rc
grep -q 'foreign key constraint fails' /tmp/hm-purge-fail.err && ok fail-sql-visible || bad fail-sql-visible
grep -q 'SQL nieudane' /tmp/hm-purge-fail.err && ok fail-warned || bad fail-warned
grep -q 'nadal jest' /tmp/hm-purge-fail.err && ok fail-row-stays || bad fail-row-stays
grep -q 'DELETE FROM websites_website' "${LOG}" && ok fail-continues || bad fail-continues
# błąd website DELETE nie jest wyciszany w tej funkcji
grep -n 'hm_cp_sql_try "DELETE FROM websiteFunctions_websites' commands/delete-site/delete.sh \
  | grep -q '2>/dev/null' && bad website-delete-not-silenced || ok website-delete-not-silenced

rm -f "${LOG}" /tmp/hm-purge-ok.out /tmp/hm-purge-fail.out /tmp/hm-purge-fail.err

if [[ "${fail}" -ne 0 ]]; then
  echo "FAILED"
  exit 1
fi
echo "ALL OK"
exit 0
