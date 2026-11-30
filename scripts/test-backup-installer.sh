#!/usr/bin/env bash
# --make-installer: parser flagi + składnia wygenerowanego install.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export HMTOOLS_ROOT="$PWD"
# shellcheck disable=SC1091
source lib/common/ui.sh
# shellcheck disable=SC1091
source commands/backup/installer.sh

fail=0
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1"; fail=1; }

hm_backup_take_installer_flag --make-installer shop.test
[[ "${HM_BACKUP_MAKE_INSTALLER}" == "1" ]] && ok "flag-on" || bad "flag-on"
[[ "${HM_BACKUP_ARGS_REST[0]}" == "shop.test" ]] && ok "flag-domain-after" || bad "flag-domain-after"

hm_backup_take_installer_flag shop.test --make-installer
[[ "${HM_BACKUP_MAKE_INSTALLER}" == "1" && "${HM_BACKUP_ARGS_REST[0]}" == "shop.test" ]] \
  && ok "flag-domain-before" || bad "flag-domain-before"

hm_backup_take_installer_flag shop.test
[[ "${HM_BACKUP_MAKE_INSTALLER}" == "0" ]] && ok "flag-off" || bad "flag-off"

if hm_backup_take_installer_flag --nope >/dev/null 2>&1; then
  bad "flag-unknown"
else
  ok "flag-unknown"
fi

out="$(mktemp)"
hm_backup_render_installer \
  --out "${out}" \
  --domain "o'reilly.test" \
  --stamp "20260101T000000" \
  --root "/home/o'reilly.test" \
  --docroot "/home/o'reilly.test/public_html" \
  --user "shopuser" \
  --home "/home/o'reilly.test" \
  --php "8.3" \
  --host "vps-a" \
  --db "shop_db|shop_u" \
  --db "other|"
bash -n "${out}" && ok "install-bash-n" || bad "install-bash-n"
grep -q "reilly.test" "${out}" && ok "install-domain" || bad "install-domain"
grep -q "shopuser" "${out}" && ok "install-user" || bad "install-user"
grep -q "shop_db|shop_u" "${out}" && ok "install-db" || bad "install-db"
grep -q "Katalog, do którego wypakować pliki serwisu" "${out}" && ok "install-ask-dir" || bad "install-ask-dir"
grep -q "Utwórz konto jak w kopii" "${out}" && ok "install-ask-ssh" || bad "install-ask-ssh"
grep -q "Utwórz nowego usera MySQL" "${out}" && ok "install-ask-dbuser" || bad "install-ask-dbuser"
grep -q "bash install.sh" "${out}" && ok "install-usage" || bad "install-usage"
rm -f "${out}"

# pusta lista baz też się parsuje
out="$(mktemp)"
hm_backup_render_installer --out "${out}" --domain "plain.test" --stamp s --root /home/plain.test \
  --docroot /home/plain.test/public_html --user "" --home "" --php "" --host ""
bash -n "${out}" && ok "install-empty-db" || bad "install-empty-db"
rm -f "${out}"

grep -q 'make-installer' commands/backup/main.sh && ok "help-flag" || bad "help-flag"
grep -q 'cmd_site_backup "$@"' commands/_dispatch.sh && ok "dispatch-args" || bad "dispatch-args"

if [[ "${fail}" -ne 0 ]]; then
  echo "FAILED"
  exit 1
fi
echo "ALL OK"
exit 0
