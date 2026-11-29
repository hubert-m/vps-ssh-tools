#!/usr/bin/env bash
# users — konta systemowe (admin/deploy), sudoers.d, audyt UID 0


_hm_cmd_help users <<'EOF'
Użycie:
  users [list]                         Lista kont (UID, shell, sudo, klucze)
  users add <login> --key <plik|URL> [--sudo] [--expire YYYY-MM-DD]
  users lock|unlock|expire|del <login> [--force]
  users sudo grant|revoke <login>
  users audit                          UID 0, puste hasła, NOPASSWD, shell

Ochrona: root i użytkownik bieżącej sesji — wymaga --force (+ potwierdzenie).
sudoers zapisywany atomowo z walidacją visudo -c.
EOF

hm_users_passwd_file() { printf '%s' "${HM_USERS_PASSWD:-/etc/passwd}"; }
hm_users_shadow_file() { printf '%s' "${HM_USERS_SHADOW:-/etc/shadow}"; }
hm_users_sudoers_dir() { printf '%s' "${HM_USERS_SUDOERS_D:-/etc/sudoers.d}"; }
hm_users_home_base() { printf '%s' "${HM_USERS_HOME_BASE:-/home}"; }

hm_users_session_login() {
  local u
  u="$(id -un 2>/dev/null || true)"
  [[ -n "${u}" ]] || u="${USER:-}"
  printf '%s' "${u}"
}

hm_users_uid_min() {
  local v
  v="$(awk '/^UID_MIN/{print $2; exit}' /etc/login.defs 2>/dev/null || true)"
  [[ "${v}" =~ ^[0-9]+$ ]] || v=1000
  printf '%s' "${v}"
}

# Konta usług — nigdy nie kasuj przez users del (nawet z --force).
hm_users_is_service_login() {
  local login="$1"
  case "${login}" in
    root|daemon|bin|sys|sync|games|man|lp|mail|news|uucp|proxy|www-data|backup|list|irc|gnats|nobody|\
    systemd-*|messagebus|syslog|_apt|tss|uuidd|tcpdump|landscape|pollinate|sshd|mysql|mariadb|\
    postgres|redis|nginx|apache|httpd|ftp|postfix|dovecot|named|bind|memcache|memcached|\
    elasticsearch|mongodb|mongo|rabbitmq|docker|lxd|lightdm|gdm|colord|cups-pk-helper|\
    geoclue|pulse|rtkit|saned|speech-dispatcher|usbmux|dnsmasq|libvirt*|qemu)
      return 0
      ;;
  esac
  return 1
}

# Czy login jest właścicielem serwisu (manifest / discover)? stdout = domena gdy tak.
hm_users_site_owner_domain() {
  local login="$1" dir f domain user
  if declare -F hm_site_manifest_dir >/dev/null 2>&1; then
    dir="$(hm_site_manifest_dir)"
  else
    dir="${HM_SITE_MANIFEST_DIR:-/etc/hmtools/sites}"
  fi
  if [[ -d "${dir}" ]]; then
    for f in "${dir}"/*.json; do
      [[ -f "${f}" && ! -L "${f}" ]] || continue
      if hm_have_cmd jq; then
        user="$(jq -r '.user // empty' "${f}" 2>/dev/null || true)"
      else
        user="$(sed -n 's/.*"user"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "${f}" | head -1)"
      fi
      [[ "${user}" == "${login}" ]] || continue
      domain="$(basename "${f}" .json)"
      printf '%s' "${domain}"
      return 0
    done
  fi
  if declare -F hm_discover_sites >/dev/null 2>&1; then
    hm_discover_sites >/dev/null 2>&1 || true
    local other row ou
    for other in "${HM_SITES_LIST[@]:-}"; do
      [[ -n "${other}" ]] || continue
      row="$(hm_resolve_site_paths "${other}" 2>/dev/null || true)"
      [[ -n "${row}" ]] || continue
      ou="$(printf '%s\n' "${row}" | awk -F'\t' '{print $7}' | cut -d'|' -f1)"
      if declare -F hm_tsv_unfield >/dev/null 2>&1; then
        ou="$(hm_tsv_unfield "${ou}")"
      elif [[ "${ou}" == "-" ]]; then
        ou=""
      fi
      if [[ -n "${ou}" && "${ou}" == "${login}" ]]; then
        printf '%s' "${other}"
        return 0
      fi
    done
  fi
  return 1
}

hm_users_protected_target() {
  local login="$1" force="${2:-0}"
  local me uid uid_min site_dom shell home
  me="$(hm_users_session_login)"
  if [[ "${login}" == "root" || "${login}" == "${me}" ]]; then
    if [[ "${force}" != "1" ]]; then
      hm_err "Odmowa: ${login} (root/sesja) — użyj --force i potwierdź."
      return 1
    fi
  fi
  if hm_users_is_service_login "${login}"; then
    hm_err "Odmowa: ${login} to konto systemowe/usługowe — nie usuwa się przez users del."
    return 1
  fi
  uid="$(getent passwd "${login}" 2>/dev/null | cut -d: -f3)"
  if [[ -z "${uid}" && -f "$(hm_users_passwd_file)" ]]; then
    uid="$(awk -F: -v u="${login}" '$1==u{print $3; exit}' "$(hm_users_passwd_file)")"
  fi
  uid_min="$(hm_users_uid_min)"
  if [[ "${uid}" =~ ^[0-9]+$ && "${uid}" -lt "${uid_min}" && "${login}" != "root" ]]; then
    if [[ "${force}" != "1" ]]; then
      hm_err "Odmowa: ${login} ma UID ${uid} < UID_MIN=${uid_min} (konto systemowe) — użyj --force tylko świadomie."
      return 1
    fi
  fi
  shell="$(getent passwd "${login}" 2>/dev/null | cut -d: -f7)"
  if [[ -z "${shell}" && -f "$(hm_users_passwd_file)" ]]; then
    shell="$(awk -F: -v u="${login}" '$1==u{print $7; exit}' "$(hm_users_passwd_file)")"
  fi
  case "${shell}" in
    */nologin|*/false)
      if [[ "${force}" != "1" && "${uid}" =~ ^[0-9]+$ && "${uid}" -lt "${uid_min}" ]]; then
        hm_err "Odmowa: ${login} (shell ${shell}, UID systemowy) — użyj --force tylko świadomie."
        return 1
      fi
      ;;
  esac
  site_dom="$(hm_users_site_owner_domain "${login}" 2>/dev/null || true)"
  if [[ -n "${site_dom}" ]]; then
    hm_err "Odmowa: konto ${login} należy do serwisu ${site_dom} — użyj: webs delete ${site_dom}"
    return 1
  fi
  return 0
}

# Czy wolno userdel -r? home musi być /home/<login>, nie docroot serwisu.
hm_users_del_may_remove_home() {
  local login="$1" home home_rp want
  home="$(getent passwd "${login}" 2>/dev/null | cut -d: -f6)"
  if [[ -z "${home}" && -f "$(hm_users_passwd_file)" ]]; then
    home="$(awk -F: -v u="${login}" '$1==u{print $6; exit}' "$(hm_users_passwd_file)")"
  fi
  [[ -n "${home}" ]] || return 1
  home_rp="$(realpath -m "${home}" 2>/dev/null || echo "${home}")"
  want="$(realpath -m "$(hm_users_home_base)/${login}" 2>/dev/null || echo "$(hm_users_home_base)/${login}")"
  [[ "${home_rp}" == "${want}" ]] || return 1
  # nie usuwaj jeśli home = root domeny (/home/shop.test ≠ /home/shopuser)
  if [[ -d "${home_rp}" ]]; then
    local other row root
    if declare -F hm_discover_sites >/dev/null 2>&1; then
      hm_discover_sites >/dev/null 2>&1 || true
      for other in "${HM_SITES_LIST[@]:-}"; do
        row="$(hm_resolve_site_paths "${other}" 2>/dev/null || true)"
        [[ -n "${row}" ]] || continue
        root="$(printf '%s\n' "${row}" | awk -F'\t' '{print $2}')"
        if declare -F hm_tsv_unfield >/dev/null 2>&1; then
          root="$(hm_tsv_unfield "${root}")"
        fi
        root="$(realpath -m "${root}" 2>/dev/null || echo "${root}")"
        if [[ -n "${root}" && "${root}" == "${home_rp}" ]]; then
          return 1
        fi
      done
    fi
  fi
  return 0
}

hm_users_in_sudo_group() {
  local login="$1" g
  for g in $(id -nG "${login}" 2>/dev/null || true); do
    case "${g}" in sudo|wheel|admin) return 0 ;; esac
  done
  [[ -f "$(hm_users_sudoers_dir)/hm-${login}" ]] && return 0
  return 1
}

hm_users_ssh_key_stats() {
  local login="$1" home ak n=0
  home="$(getent passwd "${login}" 2>/dev/null | cut -d: -f6)"
  [[ -z "${home}" && -f "$(hm_users_passwd_file)" ]] && \
    home="$(awk -F: -v u="${login}" '$1==u{print $6; exit}' "$(hm_users_passwd_file)")"
  ak="${home}/.ssh/authorized_keys"
  if [[ -f "${ak}" && ! -L "${ak}" ]]; then
    n="$(grep -cE '^(ssh-|ecdsa-|sk-)' "${ak}" 2>/dev/null || true)"
    [[ "${n}" =~ ^[0-9]+$ ]] || n=0
  fi
  printf '%s' "${n}"
}

cmd_users_list() {
  local pf line login uid shell home groups last keys
  pf="$(hm_users_passwd_file)"
  echo "${C_BOLD}users${C_RESET}"
  printf '%-16s %6s %-18s %-10s %5s %s\n' "LOGIN" "UID" "SHELL" "SUDO" "KEYS" "HOME"
  while IFS= read -r line || [[ -n "${line}" ]]; do
    [[ "${line}" == \#* || -z "${line}" ]] && continue
    login="${line%%:*}"
    uid="$(printf '%s' "${line}" | cut -d: -f3)"
    home="$(printf '%s' "${line}" | cut -d: -f6)"
    shell="$(printf '%s' "${line}" | cut -d: -f7)"
    # pomiń typowe konta systemowe bez logowania (UID < 1000), pokaż root
    if [[ "${uid}" =~ ^[0-9]+$ && "${uid}" -lt 1000 && "${login}" != "root" ]]; then
      continue
    fi
    if hm_users_in_sudo_group "${login}" 2>/dev/null; then
      groups="yes"
    else
      groups="no"
    fi
    keys="$(hm_users_ssh_key_stats "${login}")"
    printf '%-16s %6s %-18s %-10s %5s %s\n' "${login}" "${uid}" "${shell}" "${groups}" "${keys}" "${home}"
  done < "${pf}"
}

# Pobiera klucz do pliku tmp (0600). Tylko https:// (nie http://).
hm_users_fetch_key() {
  local keysrc="$1" dest="$2"
  case "${keysrc}" in
    http://*)
      hm_err "Klucz SSH tylko przez https:// (odmowa http:// — ryzyko MITM)."
      return 1
      ;;
    https://github.com/*)
      if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
        printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKeyFromGithub fixture\n' > "${dest}"
        return 0
      fi
      curl --proto '=https' --tlsv1.2 -fsSL "${keysrc%/}.keys" > "${dest}" \
        || curl --proto '=https' --tlsv1.2 -fsSL "${keysrc}" > "${dest}" \
        || { hm_err "Nie pobrano klucza z ${keysrc}"; return 1; }
      ;;
    https://*)
      if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
        printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKeyUrl fixture\n' > "${dest}"
        return 0
      fi
      curl --proto '=https' --tlsv1.2 -fsSL "${keysrc}" > "${dest}" \
        || { hm_err "Nie pobrano klucza z ${keysrc}"; return 1; }
      ;;
    *)
      [[ -f "${keysrc}" && ! -L "${keysrc}" ]] || { hm_err "Brak pliku klucza: ${keysrc}"; return 1; }
      cat "${keysrc}" > "${dest}"
      ;;
  esac
}

# Filtruje tmp → tylko linie, które ssh-keygen -l -f akceptuje (albo regex w teście).
hm_users_filter_valid_keys() {
  local src="$1" dest="$2" line n=0 ftmp _kre
  # Ten sam katalog typów co hm_access_is_valid_ssh_key_line (nie „ssh-” + spacja)
  _kre='^[[:space:]]*(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384|ecdsa-sha2-nistp521|sk-ssh-ed25519@openssh\.com|sk-ecdsa-sha2-nistp256@openssh\.com)[[:space:]]+[A-Za-z0-9+/=]+([[:space:]]+[^[:cntrl:]]*)?$'
  : > "${dest}"
  while IFS= read -r line || [[ -n "${line}" ]]; do
    [[ -z "${line}" || "${line}" == \#* ]] && continue
    # jedna linia bez sterujących; preferuj wspólny walidator access
    if declare -F hm_access_is_valid_ssh_key_line >/dev/null 2>&1; then
      hm_access_is_valid_ssh_key_line "${line}" || continue
    else
      [[ "${line}" == *$'\n'* || "${line}" == *$'\r'* ]] && continue
      [[ "${line}" =~ ${_kre} ]] || continue
    fi
    if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
      printf '%s\n' "${line}" >> "${dest}"
      n=$((n + 1))
      continue
    fi
    ftmp="$(mktemp)"
    printf '%s\n' "${line}" > "${ftmp}"
    if ssh-keygen -l -f "${ftmp}" >/dev/null 2>&1; then
      printf '%s\n' "${line}" >> "${dest}"
      n=$((n + 1))
    fi
    rm -f "${ftmp}"
  done < "${src}"
  [[ "${n}" -gt 0 ]] || { hm_err "Brak poprawnych kluczy publicznych SSH."; return 1; }
  return 0
}

hm_users_install_key() {
  local login="$1" keysrc="$2" home ak raw filtered
  home="$(awk -F: -v u="${login}" '$1==u{print $6; exit}' "$(hm_users_passwd_file)")"
  [[ -n "${home}" ]] || home="$(hm_users_home_base)/${login}"
  mkdir -p "${home}/.ssh"
  chmod 700 "${home}/.ssh"
  ak="${home}/.ssh/authorized_keys"
  raw="$(mktemp)"; filtered="$(mktemp)"
  chmod 0600 "${raw}" "${filtered}"
  if ! hm_users_fetch_key "${keysrc}" "${raw}"; then
    rm -f "${raw}" "${filtered}"
    return 1
  fi
  if ! hm_users_filter_valid_keys "${raw}" "${filtered}"; then
    rm -f "${raw}" "${filtered}"
    return 1
  fi
  cat "${filtered}" >> "${ak}"
  chmod 600 "${ak}"
  rm -f "${raw}" "${filtered}"
  if declare -F hm_have_cmd >/dev/null 2>&1 && hm_have_cmd chown; then
    chown -R "${login}:${login}" "${home}/.ssh" 2>/dev/null || true
  fi
  return 0
}

hm_users_add_rollback() {
  local login="$1"
  cmd_users_sudo revoke "${login}" 2>/dev/null || true
  if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
    local pf
    pf="$(hm_users_passwd_file)"
    if [[ -f "${pf}" ]]; then
      grep -v "^${login}:" "${pf}" > "${pf}.tmp" && mv -f "${pf}.tmp" "${pf}"
    fi
    rm -rf -- "$(hm_users_home_base)/${login}"
    return 0
  fi
  userdel -r "${login}" 2>/dev/null || userdel "${login}" 2>/dev/null || true
}

cmd_users_add() {
  local login="${1:-}" key="" sudo=0 expire="" force=0 a raw filtered
  shift || true
  while [[ $# -gt 0 ]]; do
    a="$1"; shift || true
    case "${a}" in
      --key) key="${1:-}"; shift || true ;;
      --key=*) key="${a#--key=}" ;;
      --sudo) sudo=1 ;;
      --expire) expire="${1:-}"; shift || true ;;
      --expire=*) expire="${a#--expire=}" ;;
      --force) force=1 ;;
      *) hm_err "Nieznane: ${a}"; return 1 ;;
    esac
  done
  [[ -n "${login}" && -n "${key}" ]] || {
    hm_err "Użycie: users add <login> --key <plik|URL> [--sudo] [--expire YYYY-MM-DD]"
    return 1
  }
  [[ "${login}" =~ ^[a-z_][a-z0-9_-]*$ ]] || { hm_err "Zły login."; return 1; }

  # Walidacja klucza PRZED useradd (tmp).
  raw="$(mktemp)"; filtered="$(mktemp)"
  chmod 0600 "${raw}" "${filtered}"
  if ! hm_users_fetch_key "${key}" "${raw}"; then
    rm -f "${raw}" "${filtered}"
    return 1
  fi
  if ! hm_users_filter_valid_keys "${raw}" "${filtered}"; then
    rm -f "${raw}" "${filtered}"
    return 1
  fi

  if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
    local pf
    pf="$(hm_users_passwd_file)"
    if ! grep -q "^${login}:" "${pf}" 2>/dev/null; then
      printf '%s:x:1500:1500::%s/%s:/bin/bash\n' "${login}" "$(hm_users_home_base)" "${login}" >> "${pf}"
    fi
    mkdir -p "$(hm_users_home_base)/${login}/.ssh"
    chmod 700 "$(hm_users_home_base)/${login}/.ssh"
    cat "${filtered}" >> "$(hm_users_home_base)/${login}/.ssh/authorized_keys"
    chmod 600 "$(hm_users_home_base)/${login}/.ssh/authorized_keys"
    rm -f "${raw}" "${filtered}"
    if [[ "${sudo}" -eq 1 ]]; then
      if ! cmd_users_sudo grant "${login}"; then
        hm_users_add_rollback "${login}"
        return 1
      fi
    fi
    if [[ -n "${expire}" ]]; then
      if [[ ! "${expire}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        hm_err "Zła data --expire (YYYY-MM-DD)."
        hm_users_add_rollback "${login}"
        return 1
      fi
      printf 'expire %s %s\n' "${login}" "${expire}" >> "${HM_USERS_EXPIRE_LOG:-/dev/null}"
    fi
    hm_ok "Dodano ${login} (test fixture)"
    return 0
  fi

  if id "${login}" >/dev/null 2>&1; then
    rm -f "${raw}" "${filtered}"
    hm_err "Użytkownik ${login} już istnieje."
    return 1
  fi
  if ! useradd -m -s /bin/bash "${login}"; then
    rm -f "${raw}" "${filtered}"
    return 1
  fi
  # Zainstaluj już zwalidowany plik (bez ponownego pobierania).
  local home ak
  home="$(getent passwd "${login}" | cut -d: -f6)"
  [[ -n "${home}" ]] || home="$(hm_users_home_base)/${login}"
  mkdir -p "${home}/.ssh"
  chmod 700 "${home}/.ssh"
  ak="${home}/.ssh/authorized_keys"
  cat "${filtered}" >> "${ak}"
  chmod 600 "${ak}"
  chown -R "${login}:${login}" "${home}/.ssh" 2>/dev/null || true
  rm -f "${raw}" "${filtered}"

  if [[ "${sudo}" -eq 1 ]]; then
    if ! cmd_users_sudo grant "${login}"; then
      hm_users_add_rollback "${login}"
      return 1
    fi
  fi
  if [[ -n "${expire}" ]]; then
    if [[ ! "${expire}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
      hm_err "Zła data --expire (YYYY-MM-DD)."
      hm_users_add_rollback "${login}"
      return 1
    fi
    if ! chage -E "${expire}" "${login}" 2>/dev/null; then
      hm_err "chage -E nieudane dla ${expire}."
      hm_users_add_rollback "${login}"
      return 1
    fi
  fi
  hm_ok "Dodano ${login}"
}

cmd_users_lock() {
  local login="${1:-}" force=0
  shift || true
  [[ "${1:-}" == "--force" ]] && force=1
  [[ -n "${login}" ]] || { hm_err "Użycie: users lock <login> [--force]"; return 1; }
  hm_users_protected_target "${login}" "${force}" || return 1
  if [[ "${force}" -eq 1 ]]; then
    HM_CONFIRM_CRITICAL_NOUN="ego użytkownika" \
      hm_confirm_plan_critical "${login}" "Blokada konta chronionego." "passwd -l ${login}" || return 0
  else
    hm_confirm_plan "users lock ${login}" "Blokuje logowanie hasłem." "passwd -l ${login}" || return 0
  fi
  if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
    printf 'locked %s\n' "${login}" >> "${HM_USERS_ACTION_LOG:-/dev/null}"
    hm_ok "Zablokowano ${login} (test)"
    return 0
  fi
  passwd -l "${login}" && hm_ok "Zablokowano ${login}"
}

cmd_users_unlock() {
  local login="${1:-}"
  [[ -n "${login}" ]] || { hm_err "Użycie: users unlock <login>"; return 1; }
  hm_confirm_plan "users unlock ${login}" "Odblokowuje konto." "passwd -u ${login}" || return 0
  if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
    printf 'unlocked %s\n' "${login}" >> "${HM_USERS_ACTION_LOG:-/dev/null}"
    hm_ok "Odblokowano ${login} (test)"
    return 0
  fi
  passwd -u "${login}" && hm_ok "Odblokowano ${login}"
}

cmd_users_expire() {
  local login="${1:-}" day="${2:-}" force=0
  shift || true
  [[ "${1:-}" == "--force" ]] && force=1 && shift || true
  day="${1:-$(date -u +%Y-%m-%d)}"
  [[ -n "${login}" ]] || { hm_err "Użycie: users expire <login> [YYYY-MM-DD] [--force]"; return 1; }
  hm_users_protected_target "${login}" "${force}" || return 1
  hm_confirm_plan "users expire ${login}" "Ustawia datę wygaśnięcia ${day}." "chage -E ${day}" || return 0
  if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
    printf 'expire %s %s\n' "${login}" "${day}" >> "${HM_USERS_ACTION_LOG:-/dev/null}"
    hm_ok "Wygaśnięcie ${login} → ${day} (test)"
    return 0
  fi
  chage -E "${day}" "${login}" && hm_ok "Wygaśnięcie ${login} → ${day}"
}

cmd_users_del() {
  local login="${1:-}" force=0 rm_home=0
  shift || true
  [[ "${1:-}" == "--force" ]] && force=1
  [[ -n "${login}" ]] || { hm_err "Użycie: users del <login> [--force]"; return 1; }
  hm_users_protected_target "${login}" "${force}" || return 1
  if hm_users_del_may_remove_home "${login}"; then
    rm_home=1
  else
    hm_info "Home nie jest czystym /home/${login} (lub to katalog serwisu) — userdel bez -r."
  fi
  local del_cmd="userdel"
  [[ "${rm_home}" -eq 1 ]] && del_cmd="userdel -r"
  if [[ "${force}" -eq 1 ]]; then
    HM_CONFIRM_CRITICAL_NOUN="ego użytkownika" \
      hm_confirm_plan_critical "${login}" "Usunięcie konta chronionego (${del_cmd})." "${del_cmd} ${login}" || return 0
  else
    hm_confirm_plan "users del ${login}" "Usuwa konto$([[ "${rm_home}" -eq 1 ]] && echo ' i home' || echo ' (bez -r)')." \
      "${del_cmd} ${login}" || return 0
  fi
  cmd_users_sudo revoke "${login}" 2>/dev/null || true
  if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
    local pf
    pf="$(hm_users_passwd_file)"
    grep -v "^${login}:" "${pf}" > "${pf}.tmp" && mv -f "${pf}.tmp" "${pf}"
    printf 'deleted %s rm_home=%s\n' "${login}" "${rm_home}" >> "${HM_USERS_ACTION_LOG:-/dev/null}"
    hm_ok "Usunięto ${login} (test, rm_home=${rm_home})"
    return 0
  fi
  if [[ "${rm_home}" -eq 1 ]]; then
    userdel -r "${login}" && hm_ok "Usunięto ${login} (z home)"
  else
    userdel "${login}" && hm_ok "Usunięto ${login} (home pozostawiony)"
  fi
}

hm_users_sudoers_write() {
  local login="$1" dest tmp
  dest="$(hm_users_sudoers_dir)/hm-${login}"
  tmp="$(mktemp)"
  printf '%s ALL=(ALL) ALL\n' "${login}" > "${tmp}"
  chmod 0440 "${tmp}"
  if hm_have_cmd visudo; then
    if ! visudo -c -f "${tmp}" >/dev/null 2>&1; then
      hm_err "visudo -c nie przeszedł — nie zapisuję."
      rm -f "${tmp}"
      return 1
    fi
  fi
  mkdir -p "$(hm_users_sudoers_dir)"
  mv -f "${tmp}" "${dest}"
  chmod 0440 "${dest}"
  hm_ok "sudoers: ${dest}"
}

cmd_users_sudo() {
  local action="${1:-}" login="${2:-}"
  [[ -n "${action}" && -n "${login}" ]] || {
    hm_err "Użycie: users sudo grant|revoke <login>"; return 1
  }
  case "${action}" in
    grant)
      hm_confirm_plan "users sudo grant ${login}" "Nadaje sudo przez /etc/sudoers.d/hm-${login}." \
        "visudo -c + zapis" || return 0
      hm_users_sudoers_write "${login}"
      ;;
    revoke)
      hm_confirm_plan "users sudo revoke ${login}" "Usuwa /etc/sudoers.d/hm-${login}." \
        "rm sudoers.d/hm-${login}" || return 0
      rm -f -- "$(hm_users_sudoers_dir)/hm-${login}"
      hm_ok "Usunięto sudo dla ${login}"
      ;;
    *) hm_err "Użycie: users sudo grant|revoke <login>"; return 1 ;;
  esac
}

cmd_users_audit() {
  local pf sf line login uid shell home nuid0=0
  pf="$(hm_users_passwd_file)"
  sf="$(hm_users_shadow_file)"
  echo "${C_BOLD}users audit${C_RESET}"
  while IFS= read -r line || [[ -n "${line}" ]]; do
    [[ "${line}" == \#* || -z "${line}" ]] && continue
    login="${line%%:*}"
    uid="$(printf '%s' "${line}" | cut -d: -f3)"
    shell="$(printf '%s' "${line}" | cut -d: -f7)"
    if [[ "${uid}" == "0" ]]; then
      nuid0=$((nuid0 + 1))
      [[ "${login}" != "root" ]] && echo "  ALERT drugi UID 0: ${login}"
    fi
    if [[ "${uid}" =~ ^[0-9]+$ && "${uid}" -lt 1000 ]]; then
      case "${shell}" in
        */bash|*/sh)
          case "${login}" in
            root|sync|shutdown|halt) ;;
            *) echo "  WARN shell logowania u konta systemowego: ${login} (${shell})" ;;
          esac
          ;;
      esac
    fi
  done < "${pf}"
  [[ "${nuid0}" -gt 1 ]] && echo "  ALERT liczba UID 0: ${nuid0}" || echo "  OK   jeden UID 0 (root)"
  if [[ -f "${sf}" ]]; then
    while IFS= read -r line || [[ -n "${line}" ]]; do
      login="${line%%:*}"
      local hash
      hash="$(printf '%s' "${line}" | cut -d: -f2)"
      if [[ -z "${hash}" ]]; then
        echo "  ALERT puste hasło: ${login}"
      fi
    done < "${sf}"
  fi
  local sd f
  sd="$(hm_users_sudoers_dir)"
  if [[ -d "${sd}" ]]; then
    while IFS= read -r f; do
      [[ -f "${f}" ]] || continue
      if grep -Eq 'NOPASSWD' "${f}" 2>/dev/null; then
        echo "  WARN NOPASSWD w $(basename "${f}")"
      fi
    done < <(find "${sd}" -type f 2>/dev/null || true)
  fi
}

cmd_users() {
  local sub="${1:-list}"
  shift || true
  case "${sub}" in
    list|ls|"") cmd_users_list "$@" ;;
    add) cmd_users_add "$@" ;;
    lock) cmd_users_lock "$@" ;;
    unlock) cmd_users_unlock "$@" ;;
    expire) cmd_users_expire "$@" ;;
    del|delete|rm) cmd_users_del "$@" ;;
    sudo) cmd_users_sudo "$@" ;;
    audit) cmd_users_audit "$@" ;;
    help|-h|--help) hm_help_topic users ;;
    *) hm_err "Nieznane: ${sub}. users help"; return 1 ;;
  esac
}

_hm_cmd_register users cmd_users 0 user
