#!/usr/bin/env bash
# Manifest serwisu i journal transakcji (rollback / resume).

if [[ -n "${HMTOOLS_SITE_TX_LOADED:-}" ]]; then
  return 0 2>/dev/null || true
fi
HMTOOLS_SITE_TX_LOADED=1

hm_site_manifest_dir() {
  printf '%s' "${HM_SITE_MANIFEST_DIR:-/etc/hmtools/sites}"
}

hm_site_manifest_path() {
  printf '%s/%s.json' "$(hm_site_manifest_dir)" "${1:-}"
}

# Stan kreatora poza HOME usera strony (root, 0700).
hm_site_state_dir() {
  local base="${HM_SITE_STATE_DIR:-}"
  if [[ -z "${base}" && "${HMTOOLS_TEST:-}" == "1" ]]; then
    base="${TMPDIR:-/tmp}/hmtools-site-state"
  fi
  [[ -n "${base}" ]] || base="/var/lib/hmtools/sites"
  printf '%s/%s' "${base}" "${1:-}"
}

# 0, gdy ścieżka albo któryś katalog nadrzędny jest symlinkiem.
hm_site_path_has_symlink() {
  local path="$1" cur line
  [[ -n "${path}" ]] || return 1
  cur="${path}"
  while [[ -n "${cur}" && "${cur}" != "/" ]]; do
    if [[ -e "${cur}" || -L "${cur}" ]]; then
      line="$(ls -ld -- "${cur}" 2>/dev/null || true)"
      [[ "${line}" == *"->"* ]] && return 0
    fi
    cur="$(dirname "${cur}")"
  done
  return 1
}

# Zapis bez podążania za symlinkiem (mktemp + mv w katalogu docelowym).
hm_site_write_nofollow() {
  local path="$1" dir tmp created=0
  dir="$(dirname "${path}")"
  if [[ -L "${path}" ]] || hm_site_path_has_symlink "${dir}"; then
    hm_err "Odmowa zapisu przez symlink: ${path}"
    return 1
  fi
  if [[ ! -d "${dir}" ]]; then
    mkdir -p "${dir}"
    created=1
  fi
  # Nie zmieniaj trybu istniejącego katalogu (np. HOME 0750 dla www-data).
  if [[ "${created}" -eq 1 ]]; then
    chmod 0700 "${dir}" 2>/dev/null || true
  fi
  tmp="$(mktemp "${dir}/.write.XXXXXX")"
  cat > "${tmp}"
  chmod 0600 "${tmp}" 2>/dev/null || true
  mv -f "${tmp}" "${path}"
}

# Kasowanie drzewa w HOME bez podążania za symlinkiem katalogu/pliku.
hm_site_rm_nofollow() {
  local path="$1"
  [[ -n "${path}" && "${path}" != "/" ]] || return 1
  if [[ -L "${path}" ]] || hm_site_path_has_symlink "${path}"; then
    hm_err "Odmowa kasowania przez symlink: ${path}"
    return 1
  fi
  rm -rf -- "${path}"
}

hm_site_journal_dir() {
  printf '%s' "${HM_SITE_JOURNAL_DIR:-/var/lib/hmtools/journal}"
}

hm_tx_lock_path() {
  printf '%s/site-%s.lock' "${HM_SITE_LOCK_DIR:-/run/hmtools}" "${1:-}"
}

hm_site_backup_dir() {
  local base="${HM_SITE_BACKUP_DIR:-}"
  if [[ -z "${base}" && "${HMTOOLS_TEST:-}" == "1" ]]; then
    base="${TMPDIR:-/tmp}/hmtools-site-backup"
  fi
  [[ -n "${base}" ]] || base="/var/lib/hmtools/backup"
  printf '%s/%s' "${base}" "${1:-}"
}

# Kopia pliku przed nadpisaniem (nie kasować po sukcesie — undo przywraca).
hm_site_file_backup() {
  local domain="$1" src="$2" dir dest
  [[ -f "${src}" ]] || return 1
  dir="$(hm_site_backup_dir "${domain}")"
  mkdir -p "${dir}"
  chmod 0700 "${dir}" 2>/dev/null || true
  dest="${dir}/$(basename "${src}").hmbak"
  cp -a -- "${src}" "${dest}"
  chmod 0600 "${dest}" 2>/dev/null || true
  # Kompatybilność: obok pliku też .hmbak (undo_vhost/fpm).
  cp -a -- "${src}" "${src}.hmbak" 2>/dev/null || true
  printf '%s' "${dest}"
}

hm_site_json_escape() {
  local s="${1:-}"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  printf '%s' "${s}"
}

# flock -n na FD gdy dostępne; inaczej PID + kill -0 (testy / platformy bez flock).
hm_tx_acquire() {
  local path="$1" what="$2" pid="" fd
  mkdir -p "$(dirname "${path}")"
  if [[ "${path}" == "${HM_TX_LOCK:-}" ]]; then
    [[ -n "${HM_TX_LOCK_FD:-}" || -f "${path}" ]] && return 0
  fi
  # Zwolnij poprzedni lock tego procesu (np. site → pkg).
  if [[ -n "${HM_TX_LOCK:-}" && "${HM_TX_LOCK}" != "${path}" ]]; then
    hm_tx_unlock
  fi
  if command -v flock >/dev/null 2>&1; then
    exec {fd}>>"${path}" || return 1
    if ! flock -n "${fd}"; then
      eval "exec ${fd}>&-" 2>/dev/null || true
      hm_err "Lock: ${what} jest już w trakcie."
      return 1
    fi
    printf '%s\n' "$$" > "${path}"
    chmod 0600 "${path}" 2>/dev/null || true
    HM_TX_LOCK="${path}"
    HM_TX_LOCK_FD="${fd}"
    return 0
  fi
  if [[ -f "${path}" ]]; then
    pid="$(head -1 "${path}" 2>/dev/null || true)"
    if [[ "${pid}" == "$$" && "${HM_TX_LOCK:-}" == "${path}" ]]; then
      return 0
    fi
    if [[ -n "${pid}" ]] && kill -0 "${pid}" 2>/dev/null; then
      hm_err "Lock: ${what} jest już w trakcie."
      return 1
    fi
  fi
  printf '%s\n' "$$" > "${path}"
  chmod 0600 "${path}" 2>/dev/null || true
  HM_TX_LOCK="${path}"
  HM_TX_LOCK_FD=""
}

hm_tx_lock() {
  hm_tx_acquire "$(hm_tx_lock_path "${1}")" "site new ${1}"
}

hm_tx_pkg_lock() {
  hm_tx_acquire "${HM_SITE_LOCK_DIR:-/run/hmtools}/pkg.lock" "instalacja pakietów"
}

# Globalny lock alokacji skrótu usera + CREATE DATABASE (osobny FD — nie zdejmuje locka domeny).
hm_tx_alloc_lock() {
  local path="${HM_SITE_LOCK_DIR:-/run/hmtools}/alloc.lock" fd wait_s
  if [[ -n "${HM_TX_ALLOC_FD:-}" ]]; then
    return 0
  fi
  mkdir -p "$(dirname "${path}")"
  wait_s="${HM_TX_ALLOC_WAIT:-120}"
  [[ "${wait_s}" =~ ^[0-9]+$ ]] || wait_s=120
  if command -v flock >/dev/null 2>&1; then
    exec {fd}>>"${path}" || return 1
    if ! flock -w "${wait_s}" "${fd}"; then
      eval "exec ${fd}>&-" 2>/dev/null || true
      hm_err "Lock: alokacja usera/bazy zajęta zbyt długo (${wait_s}s)."
      return 1
    fi
    HM_TX_ALLOC_FD="${fd}"
    return 0
  fi
  # bez flock: PID + krótkie oczekiwanie
  local i=0 pid
  while [[ "${i}" -lt "${wait_s}" ]]; do
    if [[ -f "${path}" ]]; then
      pid="$(head -1 "${path}" 2>/dev/null || true)"
      if [[ -n "${pid}" && "${pid}" != "$$" ]] && kill -0 "${pid}" 2>/dev/null; then
        sleep 1
        i=$((i + 1))
        continue
      fi
    fi
    printf '%s\n' "$$" > "${path}"
    chmod 0600 "${path}" 2>/dev/null || true
    HM_TX_ALLOC_FD="pid"
    return 0
  done
  hm_err "Lock: alokacja usera/bazy zajęta zbyt długo (${wait_s}s)."
  return 1
}

hm_tx_alloc_unlock() {
  if [[ -n "${HM_TX_ALLOC_FD:-}" && "${HM_TX_ALLOC_FD}" != "pid" ]]; then
    flock -u "${HM_TX_ALLOC_FD}" 2>/dev/null || true
    eval "exec ${HM_TX_ALLOC_FD}>&-" 2>/dev/null || true
  fi
  if [[ "${HM_TX_ALLOC_FD:-}" == "pid" ]]; then
    rm -f "${HM_SITE_LOCK_DIR:-/run/hmtools}/alloc.lock" 2>/dev/null || true
  fi
  unset HM_TX_ALLOC_FD
}

hm_tx_unlock() {
  if [[ -n "${HM_TX_LOCK_FD:-}" ]]; then
    flock -u "${HM_TX_LOCK_FD}" 2>/dev/null || true
    eval "exec ${HM_TX_LOCK_FD}>&-" 2>/dev/null || true
  fi
  [[ -n "${HM_TX_LOCK:-}" && -f "${HM_TX_LOCK}" ]] && rm -f "${HM_TX_LOCK}"
  HM_TX_LOCK=""
  HM_TX_LOCK_FD=""
  hm_tx_alloc_unlock
}

# Journal per domena: …/journal/<domena>/<stamp>.log (bez kolizji prefiksu).
hm_tx_journal_domain_dir() {
  printf '%s/%s' "$(hm_site_journal_dir)" "${1:-}"
}

hm_tx_journal_stamp_ok() {
  local base="$1"
  [[ "${base}" =~ ^[0-9]{8}-?[0-9]{6}\.log$ || "${base}" =~ ^[0-9]{14}\.log$ || "${base}" =~ ^[0-9]+\.log$ ]]
}

hm_tx_journal_domain_matches() {
  local file="$1" domain="$2" line hdr
  [[ -f "${file}" ]] || return 1
  line="$(head -1 "${file}" 2>/dev/null || true)"
  case "${line}" in
    "BEGIN tx ${domain}") return 0 ;;
    domain="${domain}") return 0 ;;
  esac
  hdr="$(grep -m1 '^domain=' "${file}" 2>/dev/null || true)"
  [[ "${hdr}" == "domain=${domain}" ]]
}

hm_tx_journal_open() {
  local domain="$1" dir stamp
  dir="$(hm_tx_journal_domain_dir "${domain}")"
  mkdir -p "${dir}"
  chmod 0700 "$(hm_site_journal_dir)" "${dir}" 2>/dev/null || true
  stamp="$(date +%Y%m%d-%H%M%S)"
  HM_TX_JOURNAL="${dir}/${stamp}.log"
  {
    printf 'domain=%s\n' "${domain}"
    printf 'BEGIN tx %s\n' "${domain}"
  } > "${HM_TX_JOURNAL}"
  chmod 0600 "${HM_TX_JOURNAL}" 2>/dev/null || true
}

hm_tx_latest_open() {
  local domain="$1" dir f latest="" base legacy
  dir="$(hm_tx_journal_domain_dir "${domain}")"
  if [[ -d "${dir}" ]]; then
    for f in "${dir}"/*.log; do
      [[ -f "${f}" ]] || continue
      base="$(basename "${f}")"
      hm_tx_journal_stamp_ok "${base}" || continue
      hm_tx_journal_domain_matches "${f}" "${domain}" || continue
      grep -q '^COMMIT$' "${f}" && continue
      grep -q '^ROLLBACK$' "${f}" && continue
      latest="${f}"
    done
  fi
  # Legacy: …/journal/<domena>-<stamp>.log z dokładnym dopasowaniem (bez my.test vs my.test-old.pl).
  if [[ -z "${latest}" ]]; then
    dir="$(hm_site_journal_dir)"
    if [[ -d "${dir}" ]]; then
      for f in "${dir}/${domain}-"*.log; do
        [[ -f "${f}" ]] || continue
        legacy="$(basename "${f}")"
        [[ "${legacy}" == "${domain}-"* ]] || continue
        base="${legacy#"${domain}-"}"
        hm_tx_journal_stamp_ok "${base}" || continue
        hm_tx_journal_domain_matches "${f}" "${domain}" || continue
        grep -q '^COMMIT$' "${f}" && continue
        grep -q '^ROLLBACK$' "${f}" && continue
        latest="${f}"
      done
    fi
  fi
  [[ -n "${latest}" ]] || return 1
  HM_TX_JOURNAL="${latest}"
  printf '%s' "${latest}"
}

hm_tx_begin() {
  local domain="$1"
  hm_tx_lock "${domain}" || return 1
  hm_tx_journal_open "${domain}"
  HM_TX_DOMAIN="${domain}"
}

hm_tx_step() {
  local name="$1" undo="${2:-}"
  [[ -n "${HM_TX_JOURNAL:-}" && -f "${HM_TX_JOURNAL}" ]] || return 1
  if grep -q "^DONE ${name}$" "${HM_TX_JOURNAL}"; then
    hm_info "pomijam — już jest (${name})"
    return 0
  fi
  printf 'BEGIN %s\n' "${name}" >> "${HM_TX_JOURNAL}"
  printf 'undo=%s\n' "${undo}" >> "${HM_TX_JOURNAL}"
  return 2
}

hm_tx_done() {
  local name="$1"
  printf 'DONE %s\n' "${name}" >> "${HM_TX_JOURNAL}"
}

hm_tx_note_undo() {
  local spec="$1"
  [[ -n "${HM_TX_JOURNAL:-}" && -f "${HM_TX_JOURNAL}" ]] || return 0
  printf 'undo=%s\n' "${spec}" >> "${HM_TX_JOURNAL}"
}

hm_tx_ident_ok() {
  [[ "${1:-}" =~ ^[A-Za-z0-9_]+$ ]]
}

hm_tx_undo_meta() {
  local s="$1" re
  [[ "${s}" == *$'\n'* ]] && return 0
  re='[;&<>|]|[$][(]|`'
  [[ "${s}" =~ ${re} ]]
}

hm_tx_undo_ok() {
  local spec="${1:-}" kind
  [[ -n "${spec}" ]] || return 1
  hm_tx_undo_meta "${spec}" && return 1
  if [[ "${spec}" == *$'\t'* ]]; then
    kind="${spec%%$'\t'*}"
    case "${kind}" in
      mysql-drop-db|mysql-drop-user|pg-drop|systemd-unit|nginx-vhost|fpm-pool|port-release|userdel|resource-clear|compose-down)
        return 0
        ;;
    esac
    return 1
  fi
  case "${spec}" in
    rm\ -rf\ *|rm\ -fr\ *|rm\ -f\ *|rmdir\ *|userdel\ *) return 0 ;;
  esac
  return 1
}

hm_tx_undo_legacy() {
  local spec="$1" cmd flag path
  hm_tx_undo_ok "${spec}" || return 1
  [[ "${spec}" == *$'\t'* ]] && return 1
  cmd="${spec%% *}"
  case "${cmd}" in
    rm)
      spec="${spec#rm }"
      flag="${spec%% *}"
      path="${spec#"${flag}" }"
      path="${path#" "}"
      case "${flag}" in
        -f|-rf|-fr) ;;
        *) return 1 ;;
      esac
      [[ -n "${path}" && "${path}" != *" "* ]] || return 1
      rm "${flag}" -- "${path}"
      ;;
    rmdir)
      path="${spec#rmdir }"
      [[ -n "${path}" && "${path}" != *" "* ]] || return 1
      rmdir -- "${path}"
      ;;
    userdel)
      path="${spec#userdel }"
      if [[ "${path}" == "--remove "* ]]; then
        path="${path#--remove }"
        [[ -n "${path}" && "${path}" != *" "* ]] || return 1
        id "${path}" >/dev/null 2>&1 || return 0
        userdel --remove -- "${path}" 2>/dev/null || true
      else
        [[ -n "${path}" && "${path}" != *" "* ]] || return 1
        id "${path}" >/dev/null 2>&1 || return 0
        userdel -- "${path}" 2>/dev/null || true
      fi
      ;;
    *) return 1 ;;
  esac
}

hm_tx_undo_systemd() {
  local path="$1" base
  base="$(basename "${path}")"
  [[ "${base}" == hm-*.service || "${base}" == hm-*.timer ]] || return 1
  if hm_have_cmd systemctl; then
    systemctl disable --now "${base}" >/dev/null 2>&1 || true
  fi
  rm -f -- "${path}"
}

hm_tx_find_bak() {
  local path="$1" domain="${2:-}" bak candidate
  bak="${path}.hmbak"
  [[ -f "${bak}" ]] && { printf '%s' "${bak}"; return 0; }
  if [[ -n "${domain}" ]]; then
    candidate="$(hm_site_backup_dir "${domain}")/$(basename "${path}").hmbak"
    [[ -f "${candidate}" ]] && { printf '%s' "${candidate}"; return 0; }
  fi
  return 1
}

hm_tx_undo_vhost() {
  local path="$1" domain="${HM_TX_DOMAIN:-}" bak=""
  case "${path}" in
    /etc/nginx/sites-available/*|/etc/nginx/sites-enabled/*|/etc/nginx/conf.d/*)
      ;;
    /etc/apache2/sites-available/*|/etc/apache2/sites-enabled/*|/etc/httpd/conf.d/*)
      ;;
    */sites-available/*|*/sites-enabled/*|*/conf.d/*)
      ;;
    *) return 1 ;;
  esac
  bak="$(hm_tx_find_bak "${path}" "${domain}" 2>/dev/null || true)"
  if [[ -L "${path}" ]]; then
    # Link sites-enabled: przywróć poprzedni target z .hmbak jeśli był plikiem z treścią.
    if [[ -f "${bak}" ]]; then
      local prev
      prev="$(tr -d '[:space:]' < "${bak}" 2>/dev/null || true)"
      if [[ -n "${prev}" && -e "${prev}" ]]; then
        ln -sfn "${prev}" "${path}"
        return 0
      fi
    fi
    rm -f -- "${path}"
  elif [[ -n "${bak}" && -f "${bak}" ]]; then
    cp -a -- "${bak}" "${path}"
  else
    rm -f -- "${path}"
  fi
}

hm_tx_undo_fpm() {
  local path="$1" domain="${HM_TX_DOMAIN:-}" bak="" ver=""
  [[ "${path}" == *pool.d/*.conf || "${path}" == */fpm.conf ]] || return 1
  bak="$(hm_tx_find_bak "${path}" "${domain}" 2>/dev/null || true)"
  if [[ -n "${bak}" && -f "${bak}" ]]; then
    cp -a -- "${bak}" "${path}"
  else
    rm -f -- "${path}"
  fi
  if [[ "${path}" =~ /php/([0-9]+\.[0-9]+)/ ]]; then
    ver="${BASH_REMATCH[1]}"
  fi
  if [[ -n "${ver}" ]] && declare -F hm_site_php_fpm_reload >/dev/null 2>&1; then
    hm_site_php_fpm_reload "${ver}" || true
  fi
}

hm_tx_undo_dispatch() {
  local spec="$1" kind rest a b q wd file project
  if [[ "${spec}" != *$'\t'* ]]; then
    hm_tx_undo_legacy "${spec}"
    return $?
  fi
  kind="${spec%%$'\t'*}"
  rest="${spec#*$'\t'}"
  a="${rest%%$'\t'*}"
  b=""
  if [[ "${rest}" == *$'\t'* ]]; then
    b="${rest#*$'\t'}"
  fi
  case "${kind}" in
    mysql-drop-db)
      hm_tx_ident_ok "${a}" || return 1
      declare -F hm_mysql_exec >/dev/null 2>&1 || { hm_warn "Brak mysql — nie kasuję bazy ${a}."; return 0; }
      hm_mysql_exec -e "DROP DATABASE IF EXISTS \`${a}\`;"
      ;;
    mysql-drop-user)
      hm_tx_ident_ok "${a}" || return 1
      declare -F hm_mysql_exec >/dev/null 2>&1 || { hm_warn "Brak mysql — nie kasuję usera ${a}."; return 0; }
      if declare -F hm_sql_quote >/dev/null 2>&1; then
        q="$(hm_sql_quote "${a}")"
      else
        q="'${a}'"
      fi
      hm_mysql_exec -e "DROP USER IF EXISTS ${q}@'localhost';"
      ;;
    pg-drop)
      declare -F hm_site_db_drop_postgres >/dev/null 2>&1 || { hm_warn "Brak undo PostgreSQL."; return 0; }
      hm_site_db_drop_postgres "${a}" "${b}"
      ;;
    systemd-unit) hm_tx_undo_systemd "${a}" ;;
    nginx-vhost) hm_tx_undo_vhost "${a}" ;;
    fpm-pool) hm_tx_undo_fpm "${a}" ;;
    port-release)
      if declare -F hm_site_web_port_release >/dev/null 2>&1; then
        hm_site_web_port_release "${a}"
      fi
      ;;
    compose-down)
      # a=project, b=workdir[\tcompose]
      project="${a}"
      wd="${b%%$'\t'*}"
      file=""
      if [[ "${b}" == *$'\t'* ]]; then
        file="${b#*$'\t'}"
      fi
      if declare -F hm_site_docker_down >/dev/null 2>&1; then
        hm_site_docker_down "${wd}" "${project}" "${file}"
      fi
      ;;
    resource-clear)
      if declare -F hm_site_resource_clear >/dev/null 2>&1; then
        hm_site_resource_clear "${a}"
      fi
      ;;
    userdel)
      hm_tx_undo_legacy "userdel ${a}"
      ;;
    *) return 1 ;;
  esac
}

hm_tx_rollback() {
  local domain="$1" journal line undo failed=0
  local -a failed_undos=()
  HM_TX_DOMAIN="${domain}"
  journal="$(hm_tx_latest_open "${domain}" || true)"
  [[ -n "${journal}" && -f "${journal}" ]] || { hm_err "Brak otwartego journala dla ${domain}."; return 1; }
  if ! hm_tx_journal_domain_matches "${journal}" "${domain}"; then
    hm_err "Journal nie należy do domeny ${domain}: ${journal}"
    return 1
  fi
  local -a undos=()
  while IFS= read -r line || [[ -n "${line}" ]]; do
    [[ "${line}" == undo=* ]] || continue
    undo="${line#undo=}"
    [[ -n "${undo}" ]] && undos+=("${undo}")
  done < "${journal}"
  # Zawsze zwolnij port i wyczyść resources — nawet gdy nie było w journalu.
  undos+=("$(printf 'port-release\t%s' "${domain}")")
  undos+=("$(printf 'resource-clear\t%s' "${domain}")")
  local i
  for ((i = ${#undos[@]} - 1; i >= 0; i--)); do
    undo="${undos[$i]}"
    if ! hm_tx_undo_ok "${undo}"; then
      hm_warn "Odrzucono undo (kontynuuję): ${undo}"
      failed=1
      failed_undos+=("${undo}")
      continue
    fi
    if ! hm_tx_undo_dispatch "${undo}"; then
      hm_warn "undo nieudane (kontynuuję): ${undo}"
      failed=1
      failed_undos+=("${undo}")
    fi
  done
  printf 'ROLLBACK\n' >> "${journal}"
  hm_tx_unlock
  if [[ "${failed}" -eq 1 ]]; then
    hm_warn "Cofnięto ${domain} z błędami (${#failed_undos[@]} undo): ${failed_undos[*]}"
  else
    hm_ok "Cofnięto niedokończone wdrożenie ${domain}."
  fi
  return 0
}

hm_tx_resume() {
  local domain="$1"
  hm_tx_lock "${domain}" || return 1
  hm_tx_latest_open "${domain}" >/dev/null || { hm_tx_unlock; hm_err "Brak czego wznawiać."; return 1; }
  if ! hm_tx_journal_domain_matches "${HM_TX_JOURNAL}" "${domain}"; then
    hm_tx_unlock
    hm_err "Journal nie należy do domeny ${domain}."
    return 1
  fi
  HM_TX_DOMAIN="${domain}"
  HM_SITE_RESUME=1
  hm_info "Wznawiam ${domain} od ostatniego DONE."
}

hm_site_manifest_record_db() {
  local domain="$1" typ="$2" name="$3" user="$4" host="$5" port="$6" extra="${7:-}"
  case "${extra}" in
    *password*|*secret*|*token*) hm_err "Manifest nie przyjmuje sekretów."; return 1 ;;
  esac
  local file
  file="$(hm_site_manifest_dir)/.${domain}.dbs"
  mkdir -p "$(hm_site_manifest_dir)"
  chmod 0700 "$(hm_site_manifest_dir)" 2>/dev/null || true
  if hm_site_path_has_symlink "${file}" || hm_site_path_has_symlink "$(dirname "${file}")"; then
    hm_err "Odmowa zapisu .dbs przez symlink."
    return 1
  fi
  printf '%s\t%s\t%s\t%s\t%s\n' "${typ}" "${name}" "${user}" "${host}" "${port}" >> "${file}"
  chmod 0600 "${file}" 2>/dev/null || true
}

hm_site_json_bool() {
  case "${1:-0}" in
    1|true|TRUE|yes) printf 'true' ;;
    *) printf 'false' ;;
  esac
}

hm_site_load_user_flags() {
  local domain="$1" envf line
  envf="$(hm_site_home "${domain}")/.config/hmtools/site.env"
  [[ -f "${envf}" ]] || return 0
  if [[ -z "${HM_SITE_USER_CREATED+x}" ]]; then
    line="$(sed -n 's/^user_created=//p' "${envf}" | head -1)"
    case "${line}" in
      true|1) HM_SITE_USER_CREATED=1 ;;
      false|0) HM_SITE_USER_CREATED=0 ;;
    esac
  fi
  if [[ -z "${HM_SITE_USER_SHARED+x}" ]]; then
    line="$(sed -n 's/^shared=//p' "${envf}" | head -1)"
    case "${line}" in
      true|1) HM_SITE_USER_SHARED=1 ;;
      false|0) HM_SITE_USER_SHARED=0 ;;
    esac
  fi
}

hm_site_manifest_write() {
  local domain="$1" user="$2" runtime="$3" web="${4:-}" envpath="$5" aliases="${6:-www}"
  local dir path tmp dbs="[]" line typ name dbuser host port first=1 ver rver mgr
  dir="$(hm_site_manifest_dir)"
  mkdir -p "${dir}"
  chmod 0700 "${dir}" 2>/dev/null || true
  path="$(hm_site_manifest_path "${domain}")"
  local dbfile="${dir}/.${domain}.dbs"
  if [[ -f "${dbfile}" ]]; then
    dbs="["
    while IFS=$'\t' read -r typ name dbuser host port; do
      [[ -n "${typ}" ]] || continue
      [[ "${first}" -eq 0 ]] && dbs+=","
      first=0
      dbs+="$(printf '{"type":"%s","name":"%s","user":"%s","host":"%s","port":"%s"}' \
        "$(hm_site_json_escape "${typ}")" "$(hm_site_json_escape "${name}")" \
        "$(hm_site_json_escape "${dbuser}")" "$(hm_site_json_escape "${host}")" \
        "$(hm_site_json_escape "${port}")")"
    done < "${dbfile}"
    dbs+="]"
  fi
  ver="v0.1.13"
  [[ -f "${HMTOOLS_ROOT:-}/VERSION" ]] && ver="$(tr -d '[:space:]' < "${HMTOOLS_ROOT}/VERSION")"
  rver="${HM_SITE_RUNTIME_VERSION:-}"
  mgr="${HM_SITE_RUNTIME_MANAGER:-}"
  hm_site_load_user_flags "${domain}"
  local user_flags=""
  if [[ -n "${HM_SITE_USER_CREATED+x}" ]]; then
    user_flags+=",\"user_created\":$(hm_site_json_bool "${HM_SITE_USER_CREATED}")"
  fi
  if [[ -n "${HM_SITE_USER_SHARED+x}" ]]; then
    user_flags+=",\"shared\":$(hm_site_json_bool "${HM_SITE_USER_SHARED}")"
  fi
  tmp="$(mktemp "${dir}/.${domain}.XXXXXX")"
  chmod 0600 "${tmp}" 2>/dev/null || true
  cat > "${tmp}" <<EOF
{"schema":1,"domain":"$(hm_site_json_escape "${domain}")","aliases":["$(hm_site_json_escape "${aliases}")"],"user":"$(hm_site_json_escape "${user}")"${user_flags},"webserver":"$(hm_site_json_escape "${web}")","runtime":{"type":"$(hm_site_json_escape "${runtime}")","version":"$(hm_site_json_escape "${rver}")","manager":"$(hm_site_json_escape "${mgr}")"},"databases":${dbs},"env_file":"$(hm_site_json_escape "${envpath}")","ssl":false,"created_by":"site new","created_at":"$(date -u +%Y-%m-%dT%H:%M:%SZ)","hmtools_version":"${ver}"}
EOF
  if hm_have_cmd jq; then
    jq -e . "${tmp}" >/dev/null || { rm -f "${tmp}"; hm_err "Manifest nie jest JSON."; return 1; }
  fi
  mv -f "${tmp}" "${path}"
  chmod 0600 "${path}" 2>/dev/null || true
  printf '%s' "${path}"
}

hm_tx_commit() {
  local domain="$1" user="$2" runtime="$3" web="${4:-}" envpath="$5"
  [[ -n "${HM_TX_JOURNAL:-}" ]] || return 1
  printf 'COMMIT\n' >> "${HM_TX_JOURNAL}"
  hm_site_manifest_write "${domain}" "${user}" "${runtime}" "${web}" "${envpath}" "${HM_SITE_ALIASES:-www}" >/dev/null
  hm_tx_unlock
}

hm_site_profile_get() {
  local file="$1" key="$2"
  sed -n "s/.*\"${key}\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "${file}" | head -1
}

hm_site_profile_load() {
  local file="$1"
  [[ -f "${file}" ]] || { hm_err "Brak profilu: ${file}"; return 1; }
  case "${file}" in
    *.yml|*.yaml)
      if [[ "${HM_SITE_YAML_FORCE:-}" == "missing" ]]; then
        hm_err "Profil YAML wymaga yq albo python3 z modułem yaml."
        return 1
      fi
      if ! hm_have_cmd yq && { ! hm_have_cmd python3 || ! python3 -c 'import yaml' >/dev/null 2>&1; }; then
        hm_err "Profil YAML wymaga yq albo python3 z modułem yaml."
        return 1
      fi
      if hm_have_cmd yq; then
        HM_SITE_PROFILE_PRESET="$(yq -r '.preset // ""' "${file}")"
        HM_SITE_PROFILE_RUNTIME="$(yq -r '.runtime // ""' "${file}")"
        HM_SITE_PROFILE_DB="$(yq -r '.db // ""' "${file}")"
        HM_SITE_PROFILE_WEB="$(yq -r '.webserver // ""' "${file}")"
        HM_SITE_PROFILE_PHP="$(yq -r '.php // ""' "${file}")"
        HM_SITE_PROFILE_DOMAIN="$(yq -r '.domain // ""' "${file}")"
        return 0
      fi
      local line key val
      while IFS= read -r line; do
        key="${line%%=*}"
        val="${line#*=}"
        case "${key}" in
          preset) HM_SITE_PROFILE_PRESET="${val}" ;;
          runtime) HM_SITE_PROFILE_RUNTIME="${val}" ;;
          db) HM_SITE_PROFILE_DB="${val}" ;;
          webserver) HM_SITE_PROFILE_WEB="${val}" ;;
          php) HM_SITE_PROFILE_PHP="${val}" ;;
          domain) HM_SITE_PROFILE_DOMAIN="${val}" ;;
        esac
      done < <(python3 - "${file}" <<'PY'
import sys
try:
    import yaml
except ImportError:
    sys.exit(2)
with open(sys.argv[1], encoding="utf-8") as fh:
    data = yaml.safe_load(fh) or {}
for key in ("preset", "runtime", "db", "webserver", "php", "domain"):
    value = data.get(key, "")
    if value is None:
        value = ""
    print(f"{key}={value}")
PY
)
      return 0
      ;;
  esac
  HM_SITE_PROFILE_PRESET="$(hm_site_profile_get "${file}" preset)"
  HM_SITE_PROFILE_RUNTIME="$(hm_site_profile_get "${file}" runtime)"
  HM_SITE_PROFILE_DB="$(hm_site_profile_get "${file}" db)"
  HM_SITE_PROFILE_WEB="$(hm_site_profile_get "${file}" webserver)"
  HM_SITE_PROFILE_PHP="$(hm_site_profile_get "${file}" php)"
  HM_SITE_PROFILE_DOMAIN="$(hm_site_profile_get "${file}" domain)"
}

hm_site_profile_save() {
  local dest="$1" domain="$2" preset="$3" runtime="$4" db="$5" web="$6"
  case "${preset}${runtime}${db}${web}" in
    *password*|*secret*|*token*) hm_err "Profil nie może zawierać sekretu."; return 1 ;;
  esac
  cat > "${dest}" <<EOF
{"preset":"$(hm_site_json_escape "${preset}")","runtime":"$(hm_site_json_escape "${runtime}")","db":"$(hm_site_json_escape "${db}")","webserver":"$(hm_site_json_escape "${web}")","domain":"$(hm_site_json_escape "${domain}")"}
EOF
  hm_ok "Profil zapisany: ${dest}"
}

hm_site_manifest_redacted() {
  sed -E 's/(password|secret|token)":"[^"]*"/\1":"****"/g' "$1"
}

cmd_site_manifest() {
  local domain="${1:-${HM_SITE_BASE_DOMAIN:-${HM_SITE_DOMAIN:-}}}" path
  [[ -n "${domain}" ]] || { hm_err "Użycie: site manifest <domena>"; return 1; }
  path="$(hm_site_manifest_path "${domain}")"
  [[ -f "${path}" ]] || { hm_err "Brak manifestu ${path}"; return 1; }
  hm_site_manifest_redacted "${path}"
  printf '\n'
}

cmd_site_show() {
  local domain="" json=0 a path runtime web env
  while [[ $# -gt 0 ]]; do
    a="$1"
    shift || true
    case "${a}" in
      --json) json=1 ;;
      help|-h|--help)
        echo "Użycie: site show <domena> [--json]"
        return 0
        ;;
      -*)
        hm_err "Nieznana flaga: ${a}"
        return 1
        ;;
      *)
        if [[ -z "${domain}" ]]; then
          domain="${a}"
        else
          hm_err "Za dużo argumentów: ${a}"
          return 1
        fi
        ;;
    esac
  done
  [[ -n "${domain}" ]] || domain="${HM_SITE_BASE_DOMAIN:-${HM_SITE_DOMAIN:-}}"
  [[ -n "${domain}" ]] || { hm_err "Użycie: site show <domena> [--json]"; return 1; }
  path="$(hm_site_manifest_path "${domain}")"
  [[ -f "${path}" ]] || { hm_err "Brak manifestu ${path}"; return 1; }
  if [[ "${json}" -eq 1 ]]; then
    hm_site_manifest_redacted "${path}"
    printf '\n'
    return 0
  fi
  if declare -F hm_site_show_table >/dev/null 2>&1; then
    hm_site_show_table "${domain}" "${path}"
    return $?
  fi
  runtime="$(sed -n 's/.*"runtime":{"type":"\([^"]*\)".*/\1/p' "${path}" | head -1)"
  web="$(sed -n 's/.*"webserver":"\([^"]*\)".*/\1/p' "${path}" | head -1)"
  env="$(sed -n 's/.*"env_file":"\([^"]*\)".*/\1/p' "${path}" | head -1)"
  printf 'domena\t%s\n' "${domain}"
  printf 'runtime\t%s\n' "${runtime:-brak}"
  printf 'webserver\t%s\n' "${web:-brak}"
  printf 'env\t%s\n' "${env:-brak}"
}
