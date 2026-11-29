#!/usr/bin/env bash
# mysql create: preflight chronione/istniejące user + rollback DROP DATABASE przy fail CREATE USER/GRANT
set -euo pipefail
cd "$(dirname "$0")/.."
export HMTOOLS_ROOT="$PWD"
export HMTOOLS_TEST=1

hm_err() { echo "ERR: $*" >&2; }
hm_warn() { echo "WARN: $*"; }
hm_ok() { echo "OK: $*"; }
hm_info() { :; }
hm_have_cmd() { command -v "$1" >/dev/null 2>&1; }
hm_confirm_plan() { return 0; }
hm_secret_require_delivery() { return 0; }
hm_print_secret() { return 0; }
hm_gen_password() { printf 'TestPass12xxYY'; }
hm_sql_quote() { printf "'%s'" "${1//\'/\'\'}"; }
hm_is_valid_db_name() {
  case "$1" in
    ''|mysql|information_schema|performance_schema|sys) return 1 ;;
  esac
  [[ "$1" =~ ^[A-Za-z0-9_]{1,64}$ ]]
}
hm_mysql_cli() { printf 'mysql'; }
C_BOLD=""; C_RESET=""; C_DIM=""

fail=0
ok() { printf 'OK   %s\n' "$1"; }
bad() { printf 'FAIL %s\n' "$1" >&2; fail=1; }

root="$(mktemp -d)"
trap 'rm -rf "${root}"' EXIT
export TMP_DIR="${root}"
SQL_LOG="${root}/sql.log"
EXISTING_USERS="${root}/users.txt"
: > "${SQL_LOG}"
printf '%s\n' 'shopexam_app' 'root' > "${EXISTING_USERS}"

# shellcheck disable=SC1091
source lib/db.sh

# Nadpisz po source — lib/common definiuje własne helpery
hm_gen_password() { printf 'TestPass12xxYY'; }
hm_mysql_db_exists() { return 1; }
hm_mysql_exec() {
  if [[ $# -eq 0 ]]; then
    local body
    body="$(cat || true)"
    printf 'STDIN:%s\n' "${body}" >> "${SQL_LOG}"
    if [[ "${body}" == *"CREATE USER"* && "${HM_MOCK_CREATE_USER_FAIL:-0}" == "1" ]]; then
      return 1
    fi
    return 0
  fi
  local all="$*"
  printf '%s\n' "${all}" >> "${SQL_LOG}"
  if [[ "${all}" == *"FROM mysql.user WHERE User="* ]]; then
    local u
    u="$(printf '%s' "${all}" | sed -n "s/.*User='\([^']*\)'.*/\1/p" | head -1)"
    if [[ -n "${u}" ]] && grep -qxF "${u}" "${EXISTING_USERS}" 2>/dev/null; then
      printf '1\n'
    else
      printf '0\n'
    fi
    return 0
  fi
  if [[ "${all}" == *"GRANT ALL"* && "${HM_MOCK_GRANT_FAIL:-0}" == "1" ]]; then
    return 1
  fi
  return 0
}

hm_mysql_user_protected root && ok protect-root || bad protect-root
hm_mysql_user_protected mysql && ok protect-mysql || bad protect-mysql
hm_mysql_user_protected shopexam_app && { bad protect-shop; } || ok protect-shop-ok

# chroniony user → bez CREATE DATABASE
: > "${SQL_LOG}"
if hm_mysql_create qa_dbx_root root quiet 2>/dev/null; then
  bad create-root-refused
else
  ok create-root-refused
fi
grep -q 'CREATE DATABASE' "${SQL_LOG}" && bad create-root-no-ddl || ok create-root-no-ddl

# istniejący user serwisu → bez CREATE DATABASE
: > "${SQL_LOG}"
if hm_mysql_create qa_dbx_1 shopexam_app quiet 2>/dev/null; then
  bad create-existing-refused
else
  ok create-existing-refused
fi
grep -q 'CREATE DATABASE' "${SQL_LOG}" && bad create-existing-no-ddl || ok create-existing-no-ddl

# happy path
: > "${SQL_LOG}"
HM_MYSQL_CREATE_PASS=""
if hm_mysql_create qa_ok_db qa_ok_user quiet; then
  [[ "${HM_MYSQL_CREATE_PASS}" == "TestPass12xxYY" ]] && ok create-ok || bad create-ok-pass
else
  bad create-ok
fi
grep -q 'CREATE DATABASE' "${SQL_LOG}" && ok create-ok-ddl || bad create-ok-ddl

# race: CREATE USER pada mimo preflightu → DROP DATABASE
: > "${SQL_LOG}"
export HM_MOCK_CREATE_USER_FAIL=1
if hm_mysql_create qa_race_db qa_race_user quiet 2>/dev/null; then
  bad create-user-fail-rc
else
  ok create-user-fail-rc
fi
grep -q 'DROP DATABASE IF EXISTS `qa_race_db`' "${SQL_LOG}" && ok create-user-rollback || bad create-user-rollback
unset HM_MOCK_CREATE_USER_FAIL

# GRANT pada → DROP USER + DROP DATABASE
: > "${SQL_LOG}"
export HM_MOCK_GRANT_FAIL=1
if hm_mysql_create qa_grant_db qa_grant_user quiet 2>/dev/null; then
  bad grant-fail-rc
else
  ok grant-fail-rc
fi
grep -q 'DROP DATABASE IF EXISTS `qa_grant_db`' "${SQL_LOG}" && ok grant-rollback-db || bad grant-rollback-db
grep -q 'DROP USER IF EXISTS' "${SQL_LOG}" && ok grant-rollback-user || bad grant-rollback-user
unset HM_MOCK_GRANT_FAIL

if [[ "${fail}" -ne 0 ]]; then
  echo "FAILED" >&2
  exit 1
fi
echo "ALL PASSED"
exit 0
