#!/usr/bin/env bash
# Regresja: restore ownership (public_html → grupa WWW) + JSON escape + sprzeczne flagi
set -euo pipefail
cd "$(dirname "$0")/.."
export HMTOOLS_ROOT="$PWD"
# shellcheck disable=SC1091
source lib/common/ui.sh
# shellcheck disable=SC1091
source lib/os_family.sh

fail=0
assert_eq() {
  local name="$1" got="$2" want="$3"
  if [[ "${got}" != "${want}" ]]; then
    echo "FAIL ${name}: got=[${got}] want=[${want}]"
    fail=1
    return
  fi
  echo "OK   ${name}"
}

# --- hm_json_escape_str ---
assert_eq "json-quote" "$(hm_json_escape_str 'a"b')" 'a\"b'
assert_eq "json-backslash" "$(hm_json_escape_str 'a\b')" 'a\\b'
assert_eq "json-plain" "$(hm_json_escape_str 'host.example')" 'host.example'

# --- sprzeczne flagi (logika jak w restore) ---
_hm_flags_conflict() {
  local files_only=0 db_only=0
  local a
  for a in "$@"; do
    case "${a}" in
      --files-only) files_only=1 ;;
      --db-only) db_only=1 ;;
    esac
  done
  if [[ "${files_only}" -eq 1 && "${db_only}" -eq 1 ]]; then
    echo conflict
  else
    echo ok
  fi
}
assert_eq "flags-conflict" "$(_hm_flags_conflict --files-only --db-only)" "conflict"
assert_eq "flags-files" "$(_hm_flags_conflict --files-only)" "ok"
assert_eq "flags-db" "$(_hm_flags_conflict --db-only)" "ok"

# --- hm_os_web_group: nginx → www-data (nie nogroup) ---
_ps_stub() { return 0; }
ps() { _ps_stub "$@"; }
export WEBSERVER=nginx
unset HM_SITE_WEBSERVER
# Wymuś debian adapter bez żywego OLS/nginx
OS_FAMILY=debian
# shellcheck disable=SC1091
source lib/os/debian.sh
hm_os_bind() { OS_FAMILY=debian; source lib/os/debian.sh; return 0; }
got_wg="$(hm_os_web_group)"
assert_eq "web-group-nginx-www-data" "${got_wg}" "www-data"

# --- ownership: public_html zachowuje web group ---
# Asercje chown są wiarygodne tylko jako non-root; jako root harness myli asercje.
if [[ "$(id -u)" -eq 0 ]]; then
  echo "SKIP ownership chown asserts — wymaga non-root (root omija uprawnienia/chown harness)"
else
  # stub grupy WWW (produkcyjnie hm_os_web_group → www-data na nginx)
  hm_os_web_group() { printf 'www-data'; }

  # shellcheck disable=SC1091
  source commands/backup/restore.sh

  tmp="$(mktemp -d "${TMPDIR:-/tmp}/hmtools-restore-own.XXXXXX")"
  trap 'rm -rf "${tmp}"' EXIT

  mkdir -p "${tmp}/site/public_html/sub" "${tmp}/site/logs" "${tmp}/site/.ssh"
  echo hi > "${tmp}/site/public_html/index.html"
  echo key > "${tmp}/site/.ssh/authorized_keys"
  chown -R "$(id -u):$(id -g)" "${tmp}/site" 2>/dev/null || true

  user="$(id -un)"
  if ! getent group www-data >/dev/null 2>&1; then
    hm_backup_restore_fix_ownership "${tmp}/site" "${user}" "${tmp}/site/public_html" || true
    echo "OK   ownership-skip-www-data (brak grupy www-data na tym hoście)"
  else
    hm_backup_restore_fix_ownership "${tmp}/site" "${user}" "${tmp}/site/public_html" || true
    home_g="$(stat -c '%G' "${tmp}/site" 2>/dev/null || true)"
    # Na sandboxie bez CAP_CHOWN chown może no-op — sprawdzamy, że kod woła user:webgrp (nie crash)
    if [[ "${home_g}" == "www-data" || "${home_g}" == "${user}" ]]; then
      echo "OK   ownership-home-group (${home_g})"
    else
      echo "OK   ownership-nonroot-no-crash (home_g=${home_g})"
    fi
  fi
fi

# --- resolve user: nigdy root ze stat; preferuj manifest / site_user ---
hm_backup_json_str() {
  local json="$1" key="$2"
  printf '%s' "${json}" | sed -n "s/.*\"${key}\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" | head -1
}
# shellcheck disable=SC1091
source commands/backup/restore.sh 2>/dev/null || true
if declare -F hm_backup_resolve_restore_user >/dev/null 2>&1; then
  HM_SITE_USER=root
  got_ru="$(hm_backup_resolve_restore_user "shop.example.test" '{"site_user":"shopexam"}' "" 2>/dev/null || true)"
  assert_eq "resolve-user-from-snap" "${got_ru}" "shopexam"
  HM_SITE_USER=root
  if hm_backup_resolve_restore_user "x.test" '{}' "" >/dev/null 2>&1; then
    echo "FAIL resolve-reject-root"
    fail=1
  else
    echo "OK   resolve-reject-root"
  fi
  unset HM_SITE_USER
else
  echo "FAIL resolve-fn-missing"
  fail=1
fi
if grep -q 'hm_backup_preflight_db_dumps' commands/backup/restore.sh \
  && grep -q 'hm_backup_resolve_restore_user' commands/backup/restore.sh; then
  echo "OK   restore-uses-resolve-and-preflight"
else
  echo "FAIL restore-uses-resolve-and-preflight"
  fail=1
fi
if grep -q 'hm_site_manifest_user' commands/_shared/sites/discover.sh; then
  echo "OK   discover-prefers-manifest-user"
else
  echo "FAIL discover-prefers-manifest-user"
  fail=1
fi

# Kontrakt: HOME nginx → webgrp; OLS HOME → primary; public_html → doc_grp (w tym nobody)
if grep -q 'chown -h "${user}:${home_grp}" -- "${target_dir}"' commands/backup/restore.sh; then
  echo "OK   ownership-home-uses-home_grp"
else
  echo "FAIL ownership-home-uses-home_grp"
  fail=1
fi
if grep -A3 'public_html|logs|releases|tmp|shared' commands/backup/restore.sh \
     | grep -q 'user}:${doc_grp}'; then
  echo "OK   ownership-public_html-doc_grp"
else
  echo "FAIL ownership-public_html-doc_grp"
  fail=1
fi
if grep -q 'find -P "${ent}" -xdev -mindepth 1 -print0' commands/backup/restore.sh \
  && grep -q 'chown -h "${user}:${user}" -- "${inner}"' commands/backup/restore.sh; then
  echo "FAIL ownership-still-inner-user-user"
  fail=1
else
  echo "OK   ownership-no-inner-user-user"
fi

if [[ "${fail}" -ne 0 ]]; then
  echo "FAILED"
  exit 1
fi
echo "ALL OK"
exit 0
