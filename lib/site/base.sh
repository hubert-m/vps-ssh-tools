#!/usr/bin/env bash
# Preflight, domena, user i układ katalogów dla site new.

if [[ -n "${HMTOOLS_SITE_BASE_LOADED:-}" ]]; then
  return 0 2>/dev/null || true
fi
HMTOOLS_SITE_BASE_LOADED=1

hm_site_base_os_supported() {
  local id="$1" ver="$2"
  case "${id}" in
    debian) [[ "${ver}" == "11" || "${ver}" == "12" || "${ver}" == "13" ]] ;;
    ubuntu) [[ "${ver}" == "22.04" || "${ver}" == "24.04" ]] ;;
    almalinux|rocky) [[ "${ver}" == 8* || "${ver}" == 9* ]] ;;
    *) return 1 ;;
  esac
}

hm_site_base_read_os() {
  local file="${HM_SITE_OS_FILE:-/etc/os-release}" id="" ver="" line k v
  [[ -f "${file}" ]] || { printf 'unknown\t0'; return 0; }
  while IFS= read -r line || [[ -n "${line}" ]]; do
    [[ "${line}" == *=* ]] || continue
    k="${line%%=*}"
    v="${line#*=}"
    v="${v%\"}"
    v="${v#\"}"
    case "${k}" in
      ID) id="${v}" ;;
      VERSION_ID) ver="${v}" ;;
    esac
  done < "${file}"
  printf '%s\t%s' "${id:-unknown}" "${ver:-0}"
}

hm_site_base_ram_mb() {
  local file="${HM_SITE_MEMINFO_FILE:-/proc/meminfo}"
  if [[ -f "${file}" ]]; then
    awk '/MemTotal/{print int($2/1024); exit}' "${file}"
    return 0
  fi
  printf '0'
}

hm_site_base_port_open() {
  local port="$1" kind
  kind="$(hm_site_base_port_kind "${port}")"
  [[ "${kind}" != "free" ]]
}

# web = nginx/apache/OLS, foreign = inny proces, open = słucha bez nazwy, free = nikt.
hm_site_base_port_kind() {
  local port="$1" file="${HM_SITE_SS_FILE:-}" line=""
  if [[ -n "${file}" && -f "${file}" ]]; then
    line="$(grep -E ":${port}([^0-9]|$)" "${file}" || true)"
  elif hm_have_cmd ss; then
    line="$(ss -ltnp 2>/dev/null | grep -E ":${port}([^0-9]|$)" || true)"
    if [[ -z "${line}" ]]; then
      line="$(ss -ltn 2>/dev/null | grep -E ":${port}([^0-9]|$)" || true)"
    fi
  fi
  [[ -n "${line}" ]] || { printf 'free'; return 0; }
  if printf '%s\n' "${line}" | grep -E -q 'nginx|apache2|httpd|lshttpd|litespeed|openlitespeed'; then
    printf 'web'
    return 0
  fi
  if printf '%s\n' "${line}" | grep -q 'users:'; then
    printf 'foreign'
    return 0
  fi
  printf 'open'
}

hm_site_base_disk_mb() {
  local path="${1:-/}" out="" file="${HM_SITE_DF_FILE:-}"
  if [[ -n "${HM_SITE_DISK_MB:-}" ]]; then
    printf '%s' "${HM_SITE_DISK_MB}"
    return 0
  fi
  if [[ -n "${file}" && -f "${file}" ]]; then
    out="$(awk 'NR==2 { print $1 }' "${file}")"
    if [[ ! "${out}" =~ ^[0-9]+$ ]]; then
      out="$(awk 'NR==2 { print $4 }' "${file}")"
    fi
    if [[ "${out}" =~ ^[0-9]+$ ]]; then
      printf '%s' "${out}"
      return 0
    fi
    printf '?'
    return 0
  fi
  if hm_have_cmd df; then
    out="$(df -Pm --output=avail "${path}" 2>/dev/null | awk 'NR==2 { print $1 }')"
    if [[ "${out}" =~ ^[0-9]+$ ]]; then
      printf '%s' "${out}"
      return 0
    fi
    out="$(df -Pm "${path}" 2>/dev/null | awk 'NR==2 { print $4 }')"
    if [[ "${out}" =~ ^[0-9]+$ ]]; then
      printf '%s' "${out}"
      return 0
    fi
  fi
  printf '?'
}

hm_site_base_preflight() {
  local runtime="${1:-}" id ver ram row status block=0
  IFS=$'\t' read -r id ver <<<"$(hm_site_base_read_os)"
  if hm_site_base_os_supported "${id}" "${ver}"; then
    status="OK"
  elif [[ "${ALLOW_UNSUPPORTED_OS:-}" == "1" ]]; then
    status="WARN"
  else
    status="FAIL"
    block=1
  fi
  printf '%s\t%s %s\t%s\n' "OS" "${id}" "${ver}" "${status}"
  ram="$(hm_site_base_ram_mb)"
  status="OK"
  if [[ "${ram}" =~ ^[0-9]+$ && "${ram}" -gt 0 && "${ram}" -lt 1024 ]]; then
    case "${runtime}" in
      node|dotnet) status="WARN" ;;
    esac
  fi
  printf '%s\t%s MB\t%s\n' "RAM" "${ram:-?}" "${status}"
  local disk detail k80 k443
  disk="$(hm_site_base_disk_mb /)"
  if [[ "${disk}" == "?" ]]; then
    status="WARN"
  elif [[ "${disk}" =~ ^[0-9]+$ && "${disk}" -lt 2048 ]]; then
    status="WARN"
  else
    status="OK"
  fi
  printf '%s\t%s MB\t%s\n' "DYSK" "${disk}" "${status}"
  k80="$(hm_site_base_port_kind 80)"
  k443="$(hm_site_base_port_kind 443)"
  detail="ss"
  if [[ "${k80}" == "foreign" || "${k443}" == "foreign" ]]; then
    status="WARN"
    detail="obcy"
  elif [[ "${k80}" == "web" || "${k443}" == "web" ]]; then
    status="OK"
    detail="nginx"
  elif [[ "${k80}" == "open" || "${k443}" == "open" ]]; then
    status="OK"
    detail="ss"
  else
    status="WARN"
    detail="wolny"
  fi
  printf '%s\t%s\t%s\n' "PORT-80/443" "${detail}" "${status}"
  if [[ "${HM_SITE_REPO_OK:-1}" == "1" ]]; then
    status="OK"
  else
    status="WARN"
  fi
  printf '%s\t%s\t%s\n' "REPO" "${PKG_MANAGER:-pakiety}" "${status}"
  if [[ "${HM_SITE_NTP:-synced}" == "synced" ]]; then
    status="OK"
  else
    status="WARN"
  fi
  printf '%s\t%s\t%s\n' "NTP" "${HM_SITE_NTP:-synced}" "${status}"
  printf '%s\t%s\t%s\n' "PANEL" "${PANEL:-brak}" "OK"
  printf '%s\t%s\t%s\n' "WWW" "${WEBSERVER:-brak}" "OK"
  [[ "${block}" -eq 0 ]]
}

hm_site_base_punycode() {
  local domain="$1"
  if [[ "${domain}" =~ ^[a-zA-Z0-9.-]+$ ]]; then
    printf '%s' "${domain}"
    return 0
  fi
  if [[ -n "${HM_SITE_IDN_MAP:-}" && -f "${HM_SITE_IDN_MAP}" ]]; then
    local line
    while IFS=$'\t' read -r line rest; do
      [[ "${line}" == "${domain}" ]] || continue
      printf '%s' "${rest}"
      return 0
    done < "${HM_SITE_IDN_MAP}"
  fi
  if hm_have_cmd idn2; then
    idn2 "${domain}"
    return $?
  fi
  hm_err "Nie umiem zamienić IDN na punycode: ${domain}"
  return 1
}

# Istniejący vhost / link / pula FPM o nazwie domeny (bez --adopt = zajęte).
hm_site_base_config_occupied() {
  local domain="$1" confdir d pool
  [[ -n "${domain}" ]] || return 1
  if [[ "${HM_SITE_WEB_ADOPT:-0}" == "1" ]]; then
    return 1
  fi
  for confdir in \
    "${HM_SITE_WEB_CONF_DIR:-}" \
    /etc/nginx/sites-available \
    /etc/nginx/sites-enabled \
    /etc/nginx/conf.d \
    /etc/apache2/sites-available \
    /etc/apache2/sites-enabled \
    /etc/httpd/conf.d
  do
    [[ -n "${confdir}" && -d "${confdir}" ]] || continue
    [[ -e "${confdir}/${domain}.conf" || -e "${confdir}/${domain}" ]] && return 0
  done
  if [[ -n "${OLS_VHOSTS:-}" && -e "${OLS_VHOSTS}/${domain}" ]]; then
    return 0
  fi
  for d in /etc/php/*/fpm/pool.d /etc/opt/remi/php*/php-fpm.d; do
    for pool in ${d}/${domain}.conf; do
      [[ -f "${pool}" ]] && return 0
    done
  done
  return 1
}

hm_site_base_occupied() {
  local domain="$1" home
  if declare -F hm_sc_domain_occupied >/dev/null 2>&1; then
    hm_sc_domain_occupied "${domain}" && return 0
  fi
  home="$(hm_site_home "${domain}")"
  [[ -e "${home}" ]] && return 0
  if declare -F hm_site_manifest_path >/dev/null 2>&1; then
    [[ -f "$(hm_site_manifest_path "${domain}")" ]] && return 0
  fi
  hm_site_base_config_occupied "${domain}" && return 0
  return 1
}

hm_site_base_user_exists() {
  local user="$1"
  if [[ -n "${HM_SITE_PASSWD_FILE:-}" && -f "${HM_SITE_PASSWD_FILE}" ]]; then
    grep -q "^${user}:" "${HM_SITE_PASSWD_FILE}"
    return $?
  fi
  id "${user}" >/dev/null 2>&1
}

hm_site_base_user_add() {
  local user="$1" home="$2" shell="$3" rc=0
  if [[ "${HM_SITE_USERADD_MOCK:-}" == "1" ]]; then
    printf '%s:x:1000:1000::%s:%s\n' "${user}" "${home}" "${shell}" >> "${HM_SITE_PASSWD_FILE}"
    if declare -F hm_tx_note_undo >/dev/null 2>&1; then
      hm_tx_note_undo "$(printf 'userdel\t%s' "${user}")"
    fi
    return 0
  fi
  if hm_have_cmd useradd; then
    useradd --home-dir "${home}" --shell "${shell}" --create-home "${user}" || rc=$?
    if [[ "${rc}" -eq 0 ]] && declare -F hm_tx_note_undo >/dev/null 2>&1; then
      hm_tx_note_undo "$(printf 'userdel\t%s' "${user}")"
    fi
    return "${rc}"
  fi
  hm_err "Brak useradd — nie tworzę użytkownika ${user}."
  return 1
}

hm_site_base_preset_runtime() {
  case "${1:-}" in
    ""|custom) printf '' ;;
    wordpress|laravel|symfony|php) printf 'php' ;;
    next|nuxt|node) printf 'node' ;;
    django|fastapi|python) printf 'python' ;;
    aspnet|dotnet) printf 'dotnet' ;;
    static|spa) printf 'static' ;;
    docker) printf 'docker' ;;
    *) hm_err "Nieznany preset: ${1}"; return 1 ;;
  esac
}

hm_site_base_layout() {
  local home="$1" user="$2" group="$3" releases="${4:-0}"
  local saved
  saved="$(umask)"
  (
    umask 027
    mkdir -p "${home}/releases" "${home}/shared" "${home}/logs" "${home}/tmp" "${home}/.config/hmtools"
    if [[ "${releases}" == "1" ]]; then
      local stamp
      stamp="$(date +%Y%m%d%H%M%S)"
      mkdir -p "${home}/releases/${stamp}/public_html"
      ln -sfn "releases/${stamp}" "${home}/current"
      ln -sfn "current/public_html" "${home}/public_html"
    else
      mkdir -p "${home}/public_html"
    fi
    chmod 0750 "${home}" "${home}/logs" || true
    if [[ ! -e "${home}/shared/.env" ]]; then
      ( umask 077; : > "${home}/shared/.env"; )
    fi
    chmod 0600 "${home}/shared/.env" || true
  )
  umask "${saved}"
  hm_site_base_own 2750 "${user}" "${group}" "${home}/releases" "${home}/shared"
  if [[ "${releases}" == "1" ]]; then
    local stampdir
    stampdir="$(ls -d "${home}/releases/"[0-9]* 2>/dev/null | head -1 || true)"
    if [[ -n "${stampdir}" && -d "${stampdir}/public_html" ]]; then
      hm_site_base_own 2750 "${user}" "${group}" "${stampdir}/public_html"
    fi
  elif [[ ! -L "${home}/public_html" ]]; then
    hm_site_base_own 2750 "${user}" "${group}" "${home}/public_html"
  fi
  hm_site_base_own 0700 "${user}" "${group}" "${home}/tmp"
  if hm_site_base_user_exists "${user}"; then
    chown "${user}:${group}" "${home}" "${home}/logs" "${home}/shared/.env" 2>/dev/null || true
  fi
}

hm_site_base_own() {
  local mode="$1" user="$2" group="$3"
  shift 3
  [[ "$#" -gt 0 ]] || return 0
  if [[ -n "${HM_SITE_OWN_LOG:-}" ]]; then
    printf 'own %s %s:%s %s\n' "${mode}" "${user}" "${group}" "$*" >> "${HM_SITE_OWN_LOG}"
  fi
  if hm_have_cmd install; then
    install -d -o "${user}" -g "${group}" -m "${mode}" "$@"
    return $?
  fi
  mkdir -p "$@"
  chmod "${mode}" "$@" 2>/dev/null || {
    case "${mode}" in
      2750) chmod 0750 "$@" 2>/dev/null || true ;;
      0700) chmod 0700 "$@" 2>/dev/null || true ;;
      *) true ;;
    esac
  }
  if hm_site_base_user_exists "${user}"; then
    chown "${user}:${group}" "$@" 2>/dev/null || true
  fi
}

hm_site_base_resolve_user() {
  local domain="$1" user="${2:-}"
  if [[ -n "${user}" ]]; then
    printf '%s' "${user}"
    return 0
  fi
  if declare -F hm_sc_unix_name_for_domain >/dev/null 2>&1; then
    hm_sc_unix_name_for_domain "${domain}"
    return 0
  fi
  # Cała domena alfanum, max 8 (jak CyberPanel / hm_sc_unix_name_for_domain) —
  # nie tylko label przed kropką (shop2.test i shop2.testing → shop2tes).
  user="$(printf '%s' "${domain}" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')"
  user="${user:0:8}"
  [[ -n "${user}" ]] || user="siteuser"
  [[ "${user}" =~ ^[0-9] ]] && user="u${user:0:7}"
  printf '%s' "${user}"
}

# Top-level `.user` z manifestu (nie `databases[].user` — unikaj zachłannego sed).
hm_site_manifest_user() {
  local man="${1:-}" u=""
  [[ -n "${man}" && -f "${man}" && ! -L "${man}" ]] || return 1
  if hm_have_cmd jq; then
    u="$(jq -r '.user // empty' "${man}" 2>/dev/null || true)"
  fi
  if [[ -z "${u}" || "${u}" == "null" ]]; then
    # Pierwsze "user" w pliku = pole najwyższego poziomu (przed databases).
    u="$(grep -oE '"user"[[:space:]]*:[[:space:]]*"[^"]+"' "${man}" 2>/dev/null \
      | head -1 | sed -n 's/.*"\([^"]*\)"$/\1/p' || true)"
  fi
  [[ -n "${u}" && "${u}" != "null" ]] || return 1
  printf '%s' "${u}"
}

# User rodzica (manifest / site.env) dla --child-of.
hm_site_base_parent_user() {
  local parent="$1" man envf u
  man="$(hm_site_manifest_path "${parent}" 2>/dev/null || true)"
  if [[ -n "${man}" && -f "${man}" ]]; then
    u="$(hm_site_manifest_user "${man}" 2>/dev/null || true)"
    if [[ -n "${u}" ]]; then
      if ! hm_site_base_user_exists "${u}"; then
        hm_err "User rodzica z manifestu (${u}) nie istnieje w systemie."
        return 1
      fi
      printf '%s' "${u}"
      return 0
    fi
  fi
  envf="$(hm_site_home "${parent}")/.config/hmtools/site.env"
  if [[ -f "${envf}" ]]; then
    u="$(sed -n 's/^user=//p' "${envf}" | head -1)"
    if [[ -n "${u}" ]]; then
      if ! hm_site_base_user_exists "${u}"; then
        hm_err "User rodzica z site.env (${u}) nie istnieje w systemie."
        return 1
      fi
      printf '%s' "${u}"
      return 0
    fi
  fi
  hm_site_base_resolve_user "${parent}" ""
}

# Wolny wariant skróconego loginu (shop2tes → shop2t1 …) gdy auto-user zajęty.
hm_site_base_unique_user() {
  local base="$1" cand n=1
  cand="${base}"
  while hm_site_base_user_exists "${cand}"; do
    cand="${base:0:6}${n}"
    cand="$(printf '%s' "${cand}" | tr -cd 'a-z0-9_')"
    n=$((n + 1))
    if [[ "${n}" -gt 20 ]]; then
      hm_err "Kolizja usera ${base} — nie udało się dobrać wolnej nazwy (użyj --user)."
      return 1
    fi
  done
  printf '%s' "${cand}"
}

# Czy login należy do innego serwisu (manifest *.json)?
hm_site_base_user_owner_domain() {
  local login="$1" skip="${2:-}" dir f u domain
  if declare -F hm_site_manifest_dir >/dev/null 2>&1; then
    dir="$(hm_site_manifest_dir)"
  else
    dir="${HM_SITE_MANIFEST_DIR:-/etc/hmtools/sites}"
  fi
  [[ -d "${dir}" ]] || return 1
  for f in "${dir}"/*.json; do
    [[ -f "${f}" && ! -L "${f}" ]] || continue
    domain="$(basename "${f}" .json)"
    [[ -n "${skip}" && "${domain}" == "${skip}" ]] && continue
    u="$(hm_site_manifest_user "${f}" 2>/dev/null || true)"
    if [[ "${u}" == "${login}" ]]; then
      printf '%s' "${domain}"
      return 0
    fi
  done
  return 1
}

hm_site_base_check() {
  local domain="$1" user_arg="${2:-}" shell="${3:-nologin}" preset="${4:-}" child="${5:-}"
  local puny runtime user user_explicit=0 owner
  puny="$(hm_site_base_punycode "${domain}")" || return 1
  domain="${puny}"
  HM_SITE_BASE_DOMAIN="${domain}"
  runtime="$(hm_site_base_preset_runtime "${preset}")" || return 1
  [[ -n "${runtime}" ]] && HM_SITE_BASE_RUNTIME="${runtime}"
  hm_site_base_preflight "${runtime}" >&2 || { hm_err "Preflight: nieobsługiwany system."; return 1; }
  if hm_site_base_occupied "${domain}" && [[ "${HM_SITE_RESUME:-}" != "1" ]]; then
    hm_err "Domena zajęta: ${domain}"
    return 1
  fi
  [[ -n "${user_arg}" ]] && user_explicit=1
  if [[ -n "${child}" && -z "${user_arg}" ]]; then
    user="$(hm_site_base_parent_user "${child}")" || return 1
    user_explicit=0
  else
    user="$(hm_site_base_resolve_user "${domain}" "${user_arg}")"
  fi
  HM_SITE_BASE_USER="${user}"
  hm_is_valid_unix_user "${user}" || { hm_err "Zła nazwa użytkownika: ${user}"; return 1; }
  if [[ "${shell}" != "nologin" && "${shell}" != "bash" && "${shell}" != "/usr/sbin/nologin" && "${shell}" != "/bin/bash" ]]; then
    hm_err "Shell: nologin albo bash."
    return 1
  fi
  # Auto-user (bez --user / --child-of): kolizja skrótu → dobierz wolny wariant (nie przejmuj cudzego konta).
  # Jawne --user przy istniejącym koncie = świadomy shared.
  if [[ -z "${child}" && "${user_explicit}" -eq 0 ]] \
      && hm_site_base_user_exists "${user}" && [[ "${HM_SITE_RESUME:-}" != "1" ]]; then
    owner="$(hm_site_base_user_owner_domain "${user}" "${domain}" 2>/dev/null || true)"
    local free
    free="$(hm_site_base_unique_user "${user}")" || return 1
    if [[ -n "${owner}" ]]; then
      hm_warn "Kolizja skróconego usera ${user} (używa go serwis ${owner}) — używam ${free}."
    else
      hm_warn "Kolizja skróconego usera ${user} — używam ${free}."
    fi
    user="${free}"
    HM_SITE_BASE_USER="${user}"
  elif [[ -z "${child}" ]] && hm_site_base_user_exists "${user}" && [[ "${HM_SITE_RESUME:-}" != "1" ]]; then
    # Jawne --user: współdzielenie (bez useradd)
    owner="$(hm_site_base_user_owner_domain "${user}" "${domain}" 2>/dev/null || true)"
    if [[ -n "${owner}" ]]; then
      hm_info "User ${user} już jest (serwis ${owner}) — współdzielę konto (bez useradd)."
    else
      hm_info "User ${user} już jest — współdzielę konto (bez useradd)."
    fi
  fi
  if [[ -n "${HM_SITE_DNS_A:-}" && -n "${HM_SITE_VPS_IP:-}" && "${HM_SITE_DNS_A}" != "${HM_SITE_VPS_IP}" ]]; then
    if [[ "${HM_SITE_SSL:-}" == "1" && "${HM_SITE_CONTINUE_WITHOUT_SSL:-}" != "1" ]]; then
      hm_err "DNS A (${HM_SITE_DNS_A}) ≠ IP VPS (${HM_SITE_VPS_IP}). Użyj --continue-without-ssl."
      return 1
    fi
    hm_warn "DNS A nie wskazuje na VPS — kontynuuję bez SSL."
  fi
  HM_SITE_BASE_CHILD="${child}"
  HM_SITE_BASE_USER_EXPLICIT="${user_explicit}"
  return 0
}

hm_site_base_apply() {
  local domain="${HM_SITE_BASE_DOMAIN:?}" user="${HM_SITE_BASE_USER:?}" shell="${1:-nologin}" preset="${2:-}" releases="${3:-0}"
  local home group runtime="${HM_SITE_BASE_RUNTIME:-}" child="${HM_SITE_BASE_CHILD:-}"
  home="$(hm_site_home "${domain}")"
  [[ "${shell}" == "nologin" ]] && shell="/usr/sbin/nologin"
  [[ "${shell}" == "bash" ]] && shell="/bin/bash"
  local created=0 shared_user=0 envf prev_created
  envf="${home}/.config/hmtools/site.env"
  # Pod alloc.lock: ponów unique tylko dla auto-usera (nie --user / --child-of)
  if [[ -z "${child}" && "${HM_SITE_BASE_USER_EXPLICIT:-0}" -eq 0 && "${HM_SITE_RESUME:-}" != "1" ]] \
      && hm_site_base_user_exists "${user}" \
      && [[ ! -f "${envf}" ]]; then
    local free
    free="$(hm_site_base_unique_user "${user}" 2>/dev/null || true)"
    if [[ -n "${free}" && "${free}" != "${user}" ]]; then
      hm_warn "Kolizja usera ${user} (równoległy site new) — używam ${free}."
      user="${free}"
      HM_SITE_BASE_USER="${user}"
      HM_SITE_USER="${user}"
      home="$(hm_site_home "${domain}")"
      envf="${home}/.config/hmtools/site.env"
    fi
  fi
  if [[ -n "${child}" ]]; then
    shared_user=1
  elif hm_site_base_user_exists "${user}"; then
    shared_user=1
    if [[ -f "${envf}" ]]; then
      prev_created="$(sed -n 's/^user_created=//p' "${envf}" | head -1)"
      if [[ "${prev_created}" == "true" || "${prev_created}" == "1" ]]; then
        created=1
        shared_user=0
      fi
    fi
    hm_info "pomijam — już jest (user ${user})"
  else
    hm_site_base_user_add "${user}" "${home}" "${shell}" || return 1
    created=1
  fi
  HM_SITE_USER_CREATED="${created}"
  HM_SITE_USER_SHARED="${shared_user}"
  group="${HM_SITE_WEB_GROUP:-www-data}"
  hm_site_base_layout "${home}" "${user}" "${group}" "${releases}" || return 1
  mkdir -p "${home}/.config/hmtools" "${home}/app" "${home}/.well-known/acme-challenge"
  {
    printf 'domain=%s\n' "${domain}"
    printf 'user=%s\n' "${user}"
    printf 'preset=%s\n' "${preset}"
    printf 'runtime=%s\n' "${runtime}"
    if [[ "${created}" -eq 1 ]]; then
      printf 'user_created=true\n'
    else
      printf 'user_created=false\n'
    fi
    if [[ "${shared_user}" -eq 1 ]]; then
      printf 'shared=true\n'
    else
      printf 'shared=false\n'
    fi
    if [[ -n "${child}" ]]; then
      printf 'child_of=%s\n' "${child}"
    fi
  } | hm_site_write_nofollow "${home}/.config/hmtools/site.env" || return 1
  if [[ "${HM_SITE_ALIASES:-www}" != "none" ]]; then
    printf '%s\n' "${HM_SITE_ALIASES:-www}" | hm_site_write_nofollow "${home}/.config/hmtools/aliases" || return 1
  fi
  if hm_site_base_user_exists "${user}"; then
    chown -R "${user}:${user}" "${home}/.config" "${home}/app" "${home}/.well-known" 2>/dev/null || true
    chown "${user}:${group}" "${home}" 2>/dev/null || true
  fi
  HM_SITE_USER="${user}"
  if [[ "${PANEL:-}" == "cyberpanel" && "${WEBSERVER:-}" != "nginx" && "${WEBSERVER:-}" != "apache" ]]; then
    hm_run cyberpanel createWebsite --domainName "${domain}" --owner admin --package Default
  fi
  hm_ok "Katalog ${home} (user ${user})."
}
