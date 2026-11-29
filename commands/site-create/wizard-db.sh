#!/usr/bin/env bash
# site new (krok baz i sekretów) oraz site env.

cmd_site_env_domain() {
  local arg="${1:-}"
  if [[ -n "${arg}" && "${arg}" != -* ]]; then
    printf '%s' "${arg}"
    return 0
  fi
  if [[ -n "${HM_SITE_DOMAIN:-}" ]]; then
    printf '%s' "${HM_SITE_DOMAIN}"
    return 0
  fi
  if [[ -n "${HM_SITE_LAST_NEW:-}" ]]; then
    printf '%s' "${HM_SITE_LAST_NEW}"
    return 0
  fi
  return 1
}

cmd_site_env() {
  local sub="${1:-list}"
  shift || true
  local domain key
  case "${sub}" in
    help|-h|--help)
      hm_help_topic env 2>/dev/null || true
      echo "Użycie: site env list [domena] | set KEY | unset KEY | show KEY"
      return 0
      ;;
    list|ls)
      domain="$(cmd_site_env_domain "${1:-}")" || {
        hm_err "Użycie: site env list [domena]  (albo use <domena>)"
        return 1
      }
      hm_site_env_list_print "${domain}"
      ;;
    set)
      key="${1:-}"
      [[ -n "${key}" ]] || { hm_err "Użycie: site env set KEY  (wartość ze stdin albo promptu, nie z argv)"; return 1; }
      if [[ -n "${2:-}" ]]; then
        hm_err "Wartość nie może być argumentem (widać ją w ps). Użyj: site env set ${key}"
        return 1
      fi
      domain="$(cmd_site_env_domain)" || { hm_err "Brak domeny (use albo wcześniejsze site new)."; return 1; }
      local val=""
      if [[ -t 0 ]]; then
        IFS= read -r -s -p "Wartość ${key}: " val
        printf '\n'
      else
        IFS= read -r val || true
      fi
      [[ -n "${val}" ]] || { hm_err "Pusta wartość."; return 1; }
      hm_site_env_upsert "${domain}" "${key}" "${val}" || return 1
      hm_ok "Zapisano ${key}."
      ;;
    unset|rm|delete)
      key="${1:-}"
      [[ -n "${key}" ]] || { hm_err "Użycie: site env unset KEY"; return 1; }
      domain="$(cmd_site_env_domain "${2:-}")" || { hm_err "Brak domeny."; return 1; }
      hm_site_env_unset_key "${domain}" "${key}" || return 1
      hm_ok "Usunięto ${key}."
      ;;
    show)
      key="${1:-}"
      [[ -n "${key}" ]] || { hm_err "Użycie: site env show KEY"; return 1; }
      domain="$(cmd_site_env_domain "${2:-}")" || { hm_err "Brak domeny."; return 1; }
      local path val
      path="$(hm_site_env_path "${domain}")"
      val="$(hm_site_env_get "${path}" "${key}" 2>/dev/null || true)"
      [[ -n "${val}" ]] || { hm_err "Brak klucza ${key}."; return 1; }
      hm_print_secret "${val}"
      ;;
    *)
      hm_err "Użycie: site env list|set|unset|show"
      return 1
      ;;
  esac
}

cmd_site_new() {
  unset HM_SITE_USER_CREATED HM_SITE_USER_SHARED
  if [[ $# -eq 0 ]] && declare -F hm_wiz_site_new >/dev/null 2>&1; then
    hm_wiz_site_new
    return $?
  fi
  local domain="" runtime="node" db="none" pg_ver="" framework="auto" yes=0 db_name="" dry=0 json=0
  local node_spec="" node_default="" pkg="" process="" start="" port="" preset=""
  local instances="1" memory="300M"
  local php_ver="" php_preset="" php_ext="" php_skel="" php_sapi="fpm" php_composer="1" php_on=0 php_harden=0
  local webserver="" vhost_kind="" proxy_port="" web_ssl=0 web_on=0
  local preset_app="" site_user="" site_shell="nologin" child_of="" releases=0 no_www=0 continue_nossl=0
  local tx_resume=0 tx_rollback=0 profile_from="" save_profile=""
  local ops_cron="" ops_cmd="" ops_worker="" ops_n="1" ops_health="" ops_port="" ops_on=0
  local dotnet_ver="" dotnet_kind="aspnetcore-runtime" dotnet_source="microsoft-repo" app_dll="" dotnet_on=0
  local python_ver="" python_source="uv" app_server="gunicorn" wsgi="" celery=0 python_on=0
  local docker_on=0 docker_image="" docker_cport="80" spa_on=0 build_cmd="" build_out="dist"
  local -a redis_roles=()
  local a
  while [[ $# -gt 0 ]]; do
    a="$1"
    shift || true
    case "${a}" in
      --runtime)
        runtime="${1:-}"; shift || true
        [[ "${runtime}" == "dotnet" ]] && dotnet_on=1
        [[ "${runtime}" == "python" ]] && python_on=1
        [[ "${runtime}" == "docker" ]] && docker_on=1
        [[ "${runtime}" == "spa" ]] && { runtime="static"; spa_on=1; }
        [[ "${runtime}" == "static" ]] && web_on=1
        ;;
      --runtime=*)
        runtime="${a#*=}"
        [[ "${runtime}" == "dotnet" ]] && dotnet_on=1
        [[ "${runtime}" == "python" ]] && python_on=1
        [[ "${runtime}" == "docker" ]] && docker_on=1
        [[ "${runtime}" == "spa" ]] && { runtime="static"; spa_on=1; }
        [[ "${runtime}" == "static" ]] && web_on=1
        ;;
      --image)
        docker_image="${1:-}"; docker_on=1; runtime="docker"; shift || true ;;
      --image=*)
        docker_image="${a#*=}"; docker_on=1; runtime="docker" ;;
      --container-port)
        docker_cport="${1:-}"; docker_on=1; shift || true ;;
      --container-port=*)
        docker_cport="${a#*=}"; docker_on=1 ;;
      --spa)
        spa_on=1; runtime="static"; web_on=1; vhost_kind="spa" ;;
      --build)
        build_cmd="${1:-}"; shift || true ;;
      --build=*)
        build_cmd="${a#*=}" ;;
      --out)
        build_out="${1:-}"; shift || true ;;
      --out=*)
        build_out="${a#*=}" ;;
      --python)
        python_ver="${1:-}"; python_on=1; shift || true ;;
      --python=*)
        python_ver="${a#*=}"; python_on=1 ;;
      --python-source)
        python_source="${1:-}"; python_on=1; shift || true ;;
      --python-source=*)
        python_source="${a#*=}"; python_on=1 ;;
      --app-server)
        app_server="${1:-}"; python_on=1; shift || true ;;
      --app-server=*)
        app_server="${a#*=}"; python_on=1 ;;
      --wsgi)
        wsgi="${1:-}"; python_on=1; shift || true ;;
      --wsgi=*)
        wsgi="${a#*=}"; python_on=1 ;;
      --celery)
        celery=1; python_on=1 ;;
      --dotnet)
        dotnet_ver="${1:-}"; dotnet_on=1; shift || true ;;
      --dotnet=*)
        dotnet_ver="${a#*=}"; dotnet_on=1 ;;
      --dotnet-kind)
        dotnet_kind="${1:-}"; dotnet_on=1; shift || true ;;
      --dotnet-kind=*)
        dotnet_kind="${a#*=}"; dotnet_on=1 ;;
      --dotnet-source)
        dotnet_source="${1:-}"; dotnet_on=1; shift || true ;;
      --dotnet-source=*)
        dotnet_source="${a#*=}"; dotnet_on=1 ;;
      --app-dll)
        app_dll="${1:-}"; dotnet_on=1; shift || true ;;
      --app-dll=*)
        app_dll="${a#*=}"; dotnet_on=1 ;;
      --db)
        db="${1:-}"; shift || true ;;
      --db=*)
        db="${a#*=}" ;;
      --pg-version)
        pg_ver="${1:-}"; shift || true ;;
      --pg-version=*)
        pg_ver="${a#*=}" ;;
      --framework)
        framework="${1:-}"; shift || true ;;
      --framework=*)
        framework="${a#*=}" ;;
      --db-name)
        db_name="${1:-}"; shift || true ;;
      --db-name=*)
        db_name="${a#*=}" ;;
      --redis)
        if [[ $# -gt 0 ]]; then
          case "${1:-}" in
            cache|queue|session|queues)
              redis_roles+=("$1")
              shift || true
              ;;
            *)
              redis_roles+=("cache")
              ;;
          esac
        else
          redis_roles+=("cache")
        fi
        ;;
      --node)
        node_spec="${1:-}"; shift || true ;;
      --node=*)
        node_spec="${a#*=}" ;;
      --node-default)
        node_default="${1:-}"; shift || true ;;
      --node-default=*)
        node_default="${a#*=}" ;;
      --pkg)
        pkg="${1:-}"; shift || true ;;
      --pkg=*)
        pkg="${a#*=}" ;;
      --process)
        process="${1:-}"; shift || true ;;
      --process=*)
        process="${a#*=}" ;;
      --start)
        start="${1:-}"; shift || true ;;
      --start=*)
        start="${a#*=}" ;;
      --port)
        port="${1:-}"; shift || true ;;
      --port=*)
        port="${a#*=}" ;;
      --preset)
        preset_app="${1:-}"
        case "${preset_app}" in
          next|nuxt|express|nest) preset="${preset_app}" ;;
        esac
        shift || true ;;
      --preset=*)
        preset_app="${a#*=}"
        case "${preset_app}" in
          next|nuxt|express|nest) preset="${preset_app}" ;;
        esac
        ;;
      --instances)
        instances="${1:-}"; shift || true ;;
      --instances=*)
        instances="${a#*=}" ;;
      --memory)
        memory="${1:-}"; shift || true ;;
      --memory=*)
        memory="${a#*=}" ;;
      --php)
        php_ver="${1:-}"; php_on=1; shift || true ;;
      --php=*)
        php_ver="${a#*=}"; php_on=1 ;;
      --php-preset)
        php_preset="${1:-}"; php_on=1; shift || true ;;
      --php-preset=*)
        php_preset="${a#*=}"; php_on=1 ;;
      --php-ext)
        php_ext="${1:-}"; php_on=1; shift || true ;;
      --php-ext=*)
        php_ext="${a#*=}"; php_on=1 ;;
      --php-skeleton)
        php_skel="${1:-}"; php_on=1; shift || true ;;
      --php-skeleton=*)
        php_skel="${a#*=}"; php_on=1 ;;
      --php-sapi)
        php_sapi="${1:-}"; php_on=1; shift || true ;;
      --php-sapi=*)
        php_sapi="${a#*=}"; php_on=1 ;;
      --php-harden)
        php_harden=1; php_on=1 ;;
      --no-composer)
        php_composer=0; php_on=1 ;;
      --webserver)
        webserver="${1:-}"; web_on=1; shift || true ;;
      --webserver=*)
        webserver="${a#*=}"; web_on=1 ;;
      --vhost-type)
        vhost_kind="${1:-}"; web_on=1; shift || true ;;
      --vhost-type=*)
        vhost_kind="${a#*=}"; web_on=1 ;;
      --proxy-port)
        proxy_port="${1:-}"; web_on=1; shift || true ;;
      --proxy-port=*)
        proxy_port="${a#*=}"; web_on=1 ;;
      --ssl)
        web_ssl=1; web_on=1 ;;
      --user)
        site_user="${1:-}"; shift || true ;;
      --user=*)
        site_user="${a#*=}" ;;
      --shell)
        site_shell="${1:-}"; shift || true ;;
      --shell=*)
        site_shell="${a#*=}" ;;
      --alias)
        HM_SITE_ALIASES="${1:-}"; shift || true ;;
      --alias=*)
        HM_SITE_ALIASES="${a#*=}" ;;
      --no-www)
        no_www=1 ;;
      --child-of)
        child_of="${1:-}"; shift || true ;;
      --child-of=*)
        child_of="${a#*=}" ;;
      --releases)
        releases=1 ;;
      --continue-without-ssl)
        continue_nossl=1 ;;
      --cron)
        ops_cron="${1:-}"; ops_on=1; shift || true ;;
      --cron=*)
        ops_cron="${a#*=}"; ops_on=1 ;;
      --cron-cmd)
        ops_cmd="${1:-}"; ops_on=1; shift || true ;;
      --cron-cmd=*)
        ops_cmd="${a#*=}"; ops_on=1 ;;
      --worker)
        ops_worker="${1:-}"; ops_on=1; shift || true ;;
      --worker=*)
        ops_worker="${a#*=}"; ops_on=1 ;;
      --workers)
        ops_n="${1:-1}"; ops_on=1; shift || true ;;
      --workers=*)
        ops_n="${a#*=}"; ops_on=1 ;;
      --health-path)
        ops_health="${1:-}"; ops_on=1; shift || true ;;
      --health-path=*)
        ops_health="${a#*=}"; ops_on=1 ;;
      --open-port)
        ops_port="${1:-}"; ops_on=1; shift || true ;;
      --open-port=*)
        ops_port="${a#*=}"; ops_on=1 ;;
      --logrotate)
        ops_on=1 ;;
      --dry-run)
        dry=1 ;;
      --json)
        json=1 ;;
      --resume)
        tx_resume=1 ;;
      --rollback)
        tx_rollback=1 ;;
      --adopt)
        HM_SITE_WEB_ADOPT=1 ;;
      --from)
        profile_from="${1:-}"; shift || true ;;
      --from=*)
        profile_from="${a#*=}" ;;
      --save-profile)
        save_profile="${1:-}"; shift || true ;;
      --save-profile=*)
        save_profile="${a#*=}" ;;
      --yes|-y) yes=1 ;;
      help|-h|--help)
        echo "Użycie: site new <domena> [--runtime node|php|static|docker] [--spa] [--image OBRAZ] [--container-port N] [--build CMD] [--out dist] [--webserver nginx] [--db mysql|postgres|sqlite|none] [--from profil.json] [--save-profile plik] [--resume] [--rollback] [--adopt] [--dry-run] [--json] [--yes]"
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

  if [[ -n "${profile_from}" ]]; then
    declare -F hm_site_profile_load >/dev/null 2>&1 || { hm_err "Brak lib/site/tx.sh."; return 1; }
    hm_site_profile_load "${profile_from}" || return 1
    [[ -z "${domain}" && -n "${HM_SITE_PROFILE_DOMAIN:-}" ]] && domain="${HM_SITE_PROFILE_DOMAIN}"
    [[ -z "${preset_app}" && -n "${HM_SITE_PROFILE_PRESET:-}" ]] && preset_app="${HM_SITE_PROFILE_PRESET}"
    [[ "${db}" == "none" && -n "${HM_SITE_PROFILE_DB:-}" ]] && db="${HM_SITE_PROFILE_DB}"
    [[ "${runtime}" == "node" && -n "${HM_SITE_PROFILE_RUNTIME:-}" ]] && runtime="${HM_SITE_PROFILE_RUNTIME}"
    if [[ -z "${php_ver}" && -n "${HM_SITE_PROFILE_PHP:-}" ]]; then
      php_ver="${HM_SITE_PROFILE_PHP}"
      php_on=1
    fi
    if [[ -z "${webserver}" && -n "${HM_SITE_PROFILE_WEB:-}" ]]; then
      webserver="${HM_SITE_PROFILE_WEB}"
      web_on=1
    fi
  fi

  [[ -n "${domain}" ]] || { hm_err "Użycie: site new <domena> --db …"; return 1; }
  hm_is_valid_domain "${domain}" || { hm_err "Nieprawidłowa domena: ${domain}"; return 1; }
  # Static/SPA/Docker → domyślnie włącz vhost (nginx), chyba że już ustawiono.
  if [[ "${runtime}" == "static" || "${spa_on}" -eq 1 || "${preset_app}" == "static" || "${preset_app}" == "spa" ]]; then
    web_on=1
    [[ -n "${webserver}" ]] || webserver="${WEBSERVER:-nginx}"
    if [[ "${spa_on}" -eq 1 || "${preset_app}" == "spa" || "${runtime}" == "spa" ]]; then
      [[ -n "${vhost_kind}" ]] || vhost_kind="spa"
    else
      [[ -n "${vhost_kind}" ]] || vhost_kind="static"
    fi
  fi
  if [[ "${docker_on}" -eq 1 || "${runtime}" == "docker" ]]; then
    docker_on=1
    runtime="docker"
    web_on=1
    [[ -n "${webserver}" ]] || webserver="${WEBSERVER:-nginx}"
    [[ -n "${vhost_kind}" ]] || vhost_kind="proxy"
  fi
  if [[ "${dry}" -eq 1 ]]; then
    if [[ "${json}" -eq 1 ]]; then
      _hm_site_new_esc() {
        local s="${1:-}"
        s="${s//\\/\\\\}"
        s="${s//\"/\\\"}"
        printf '%s' "${s}"
      }
      printf '{"dry_run":true,"domain":"%s","runtime":"%s","db":"%s","php":"%s","webserver":"%s","preset":"%s","node":"%s","process":"%s"}\n' \
        "$(_hm_site_new_esc "${domain}")" \
        "$(_hm_site_new_esc "${runtime}")" \
        "$(_hm_site_new_esc "${db}")" \
        "$(_hm_site_new_esc "${php_ver}")" \
        "$(_hm_site_new_esc "${webserver}")" \
        "$(_hm_site_new_esc "${preset_app}")" \
        "$(_hm_site_new_esc "${node_spec}")" \
        "$(_hm_site_new_esc "${process}")"
      return 0
    fi
    hm_info "dry-run: brak zmian w systemie"
    printf 'plan: domena %s, runtime %s, baza %s\n' "${domain}" "${runtime}" "${db}"
    return 0
  fi
  if [[ "${tx_rollback}" -eq 1 ]]; then
    declare -F hm_tx_rollback >/dev/null 2>&1 || { hm_err "Brak lib/site/tx.sh."; return 1; }
    hm_tx_rollback "${domain}"
    return $?
  fi
  if declare -F hm_tx_begin >/dev/null 2>&1; then
    if [[ -f "$(hm_site_manifest_path "${domain}")" && "${tx_resume}" -eq 0 ]]; then
      local _home_chk="" _user_chk="" _stale=0
      _home_chk="$(hm_site_home "${domain}" 2>/dev/null || true)"
      if [[ -z "${_home_chk}" || ! -d "${_home_chk}" ]]; then
        _stale=1
      else
        if declare -F hm_site_unix_user >/dev/null 2>&1; then
          _user_chk="$(hm_site_unix_user "${domain}" 2>/dev/null || true)"
        fi
        if [[ -z "${_user_chk}" ]]; then
          if declare -F hm_site_manifest_user >/dev/null 2>&1; then
            _user_chk="$(hm_site_manifest_user "$(hm_site_manifest_path "${domain}")" 2>/dev/null || true)"
          else
            _user_chk="$(grep -oE '"user"[[:space:]]*:[[:space:]]*"[^"]+"' "$(hm_site_manifest_path "${domain}")" 2>/dev/null \
              | head -1 | sed -n 's/.*"\([^"]*\)"$/\1/p' || true)"
          fi
        fi
        if [[ -n "${_user_chk}" ]] && ! id "${_user_chk}" >/dev/null 2>&1; then
          _stale=1
        fi
      fi
      if [[ "${_stale}" -eq 1 ]]; then
        hm_err "Stale manifest dla ${domain} (brak katalogu/usera Unix). Usuń: webs delete ${domain} — albo wznów: site new ${domain} --resume"
        return 1
      fi
      hm_info "pomijam — już jest (manifest ${domain})"
      [[ -n "${save_profile}" ]] && hm_site_profile_save "${save_profile}" "${domain}" "${preset_app}" "${runtime}" "${db}" "${webserver}"
      return 0
    fi
    if [[ "${tx_resume}" -eq 1 ]]; then
      HM_SITE_RESUME=1
      hm_tx_resume "${domain}" || return 1
    else
      hm_tx_begin "${domain}" || return 1
    fi
  fi
  if [[ "${no_www}" -eq 1 ]]; then
    HM_SITE_ALIASES="none"
  fi
  if [[ "${continue_nossl}" -eq 1 ]]; then
    HM_SITE_CONTINUE_WITHOUT_SSL=1
  fi
  HM_SITE_SSL="${web_ssl}"
  if declare -F hm_site_base_check >/dev/null 2>&1; then
    if ! hm_site_base_check "${domain}" "${site_user}" "${site_shell}" "${preset_app}" "${child_of}"; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      return 1
    fi
    [[ -n "${HM_SITE_BASE_RUNTIME:-}" && "${runtime}" == "node" ]] && runtime="${HM_SITE_BASE_RUNTIME}"
    [[ -n "${HM_SITE_BASE_DOMAIN:-}" ]] && domain="${HM_SITE_BASE_DOMAIN}"
  fi

  # Port przed kosztownymi krokami (nvm/Composer) — zajęty port = od razu błąd.
  if [[ -n "${port}" && "${port}" != "auto" ]] && declare -F hm_site_web_port_busy >/dev/null 2>&1; then
    if hm_site_web_port_busy "${port}"; then
      hm_err "Port ${port} jest zajęty (preflight)."
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      return 1
    fi
  fi

  local -a plan=("Katalog shared/.env (0600) dla ${domain}" "Silnik bazy: ${db}")
  [[ "${#redis_roles[@]}" -gt 0 ]] && plan+=("Redis: ${redis_roles[*]}")
  if [[ -n "${node_spec}${node_default}${pkg}${process}${start}${port}${preset}" ]]; then
    plan+=("Node: ${node_spec:-Active LTS} (default ${node_default:-pierwsza}), proces ${process:-pm2}")
  fi
  if [[ "${web_on}" -eq 1 && -z "${vhost_kind}" ]]; then
    case "${runtime}" in
      php) vhost_kind="php-fpm" ;;
      static) vhost_kind="static" ;;
      spa) vhost_kind="spa" ;;
      *) vhost_kind="proxy" ;;
    esac
    if [[ "${preset_app}" == "static" || "${preset_app}" == "spa" ]]; then
      vhost_kind="${preset_app}"
    elif [[ "${preset}" == "static" || "${preset}" == "spa" ]]; then
      vhost_kind="${preset}"
    fi
  fi
  # php-fpm vhost bez --php ⇒ 502 (sock bez puli). Włącz provision + domyślna active/security.
  if [[ "${web_on}" -eq 1 && "${vhost_kind}" == "php-fpm" && "${php_on}" -eq 0 ]]; then
    php_on=1
    if [[ -z "${php_ver}" ]] && declare -F hm_site_php_default_version >/dev/null 2>&1; then
      php_ver="$(hm_site_php_default_version 2>/dev/null || true)"
    fi
  fi
  if [[ "${php_on}" -eq 1 && -z "${php_ver}" ]]; then
    hm_err "Brak wspieranej wersji PHP — podaj --php X.Y albo zainstaluj: php install X.Y"
    return 1
  fi
  if [[ "${php_on}" -eq 1 ]]; then
    plan+=("PHP: ${php_ver} (${php_sapi}, preset ${php_preset:-minimal})")
  fi
  if [[ "${web_on}" -eq 1 ]]; then
    plan+=("Vhost: ${webserver:-nginx} / ${vhost_kind:-auto}")
  fi
  plan+=("Manifest bez haseł (/etc/hmtools/sites)")
  if [[ "${yes}" -eq 1 ]]; then
    hm_confirm_plan "site new — ${domain}" "Sekrety tylko w shared/.env." --yes "${plan[@]}" || return 1
  else
    hm_confirm_plan "site new — ${domain}" "Sekrety tylko w shared/.env." "${plan[@]}" || return 1
  fi

  # Alokacja skrótu usera + CREATE DATABASE — globalny lock (równoległe site new)
  if declare -F hm_tx_alloc_lock >/dev/null 2>&1; then
    hm_tx_alloc_lock || { hm_tx_rollback "${domain}" 2>/dev/null || true; return 1; }
  fi
  if declare -F hm_site_base_apply >/dev/null 2>&1 && [[ -n "${HM_SITE_BASE_DOMAIN:-}" ]]; then
    local txrc=0 home_undo=""
    home_undo="$(hm_site_home "${domain}")"
    if [[ -n "${HM_TX_JOURNAL:-}" ]]; then
      hm_tx_step layout "rm -rf ${home_undo}" || txrc=$?
      if [[ "${txrc}" -eq 2 ]]; then
        hm_site_base_apply "${site_shell}" "${preset_app}" "${releases}" || {
          hm_tx_alloc_unlock 2>/dev/null || true
          hm_tx_rollback "${domain}" || true
          return 1
        }
        hm_tx_done layout
      elif [[ "${txrc}" -ne 0 ]]; then
        hm_tx_alloc_unlock 2>/dev/null || true
        return 1
      else
        hm_info "pomijam — już jest (layout)"
      fi
    else
      hm_site_base_apply "${site_shell}" "${preset_app}" "${releases}" || {
        hm_tx_alloc_unlock 2>/dev/null || true
        return 1
      }
    fi
  fi
  _hm_site_tx_run() {
    local step="$1"
    shift
    local txrc=0
    if [[ -n "${HM_TX_JOURNAL:-}" ]] && declare -F hm_tx_step >/dev/null 2>&1; then
      hm_tx_step "${step}" "" || txrc=$?
      if [[ "${txrc}" -eq 0 ]]; then
        hm_info "pomijam — już jest (${step})"
        return 0
      fi
      if [[ "${txrc}" -ne 2 ]]; then
        return 1
      fi
    fi
    if "$@"; then
      if [[ -n "${HM_TX_JOURNAL:-}" ]] && declare -F hm_tx_done >/dev/null 2>&1; then
        hm_tx_done "${step}"
      fi
      return 0
    fi
    return 1
  }
  if ! _hm_site_tx_run db hm_site_db_provision "${domain}" "${db}" "${runtime}" "${framework}" "${pg_ver}" "${yes}" "${db_name}" "${redis_roles[@]+"${redis_roles[@]}"}"; then
    hm_tx_alloc_unlock 2>/dev/null || true
    if declare -F hm_site_db_rollback_session >/dev/null 2>&1; then
      hm_site_db_rollback_session "${domain}" || true
    fi
    [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
    hm_err "site new nieudany — cofnięto bazy utworzone w tej próbie."
    return 1
  fi
  hm_tx_alloc_unlock 2>/dev/null || true
  # --runtime node bez --node też instaluje (domyślnie Active LTS).
  if [[ "${runtime}" == "node" || -n "${node_spec}${node_default}${pkg}${process}${start}" || ( -n "${preset}" && "${runtime}" == "node" ) ]]; then
    if ! declare -F hm_site_node_provision >/dev/null 2>&1; then
      hm_err "Brak lib/site/node.sh."
      return 1
    fi
    if [[ -z "${port}" && "${yes}" -eq 0 ]] && declare -F hm_site_web_ask_port >/dev/null 2>&1; then
      local asked=""
      if asked="$(hm_site_web_ask_port)"; then
        [[ -n "${asked}" ]] && port="${asked}"
      fi
    fi
    if ! _hm_site_tx_run node hm_site_node_provision "${domain}" "${node_spec}" "${node_default}" "${pkg}" "${process}" "${start}" "${port}" "${preset}" "${instances}" "${memory}"; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      return 1
    fi
  fi
  if [[ "${php_on}" -eq 1 ]]; then
    if ! declare -F hm_site_php_provision >/dev/null 2>&1; then
      hm_err "Brak lib/site/php.sh."
      return 1
    fi
    if [[ "${php_harden}" -eq 1 ]]; then
      HM_SITE_PHP_HARDEN=1
    fi
    if ! _hm_site_tx_run php hm_site_php_provision "${domain}" "${php_ver}" "${php_preset:-minimal}" "${php_ext}" "${php_skel}" "${yes}" "${php_sapi}" "${php_composer}"; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      hm_err "site new nieudany — cofnięto wdrożenie po błędzie PHP."
      return 1
    fi
  fi
  if [[ "${dotnet_on}" -eq 1 ]]; then
    if ! declare -F hm_site_dotnet_provision >/dev/null 2>&1; then
      hm_err "Brak lib/site/dotnet.sh."
      return 1
    fi
    if ! hm_site_dotnet_provision "${domain}" "${dotnet_ver}" "${dotnet_kind}" "${dotnet_source}" "${app_dll:-App.dll}" "${port:-5000}"; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      hm_err "site new nieudany — cofnięto wdrożenie po błędzie .NET."
      return 1
    fi
  fi
  if [[ "${python_on}" -eq 1 ]]; then
    if ! declare -F hm_site_python_provision >/dev/null 2>&1; then
      hm_err "Brak lib/site/python.sh."
      return 1
    fi
    local py_fw="${framework}"
    [[ "${py_fw}" == "auto" || -z "${py_fw}" ]] && py_fw="django"
    # Jeden port z rejestru — gunicorn i vhost proxy muszą się zgadzać.
    if declare -F hm_site_web_reserve_port >/dev/null 2>&1; then
      port="$(hm_site_web_reserve_port "${domain}" "${port:-${proxy_port:-auto}}")" || {
        [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
        return 1
      }
      proxy_port="${port}"
    else
      port="${port:-8000}"
    fi
    if ! hm_site_python_provision "${domain}" "${python_ver}" "${python_source}" "${py_fw}" "${app_server}" "${wsgi}" "${celery}" "${port}"; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      hm_err "site new nieudany — cofnięto wdrożenie po błędzie Pythona."
      return 1
    fi
  fi
  if [[ "${docker_on}" -eq 1 ]]; then
    if ! declare -F hm_site_docker_provision >/dev/null 2>&1; then
      hm_err "Brak lib/site/docker.sh."
      return 1
    fi
    if ! hm_site_docker_provision "${domain}" "${docker_image}" "${docker_cport}" "${port:-${proxy_port:-auto}}" "${yes}" >/dev/null; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      hm_err "site new nieudany — cofnięto wdrożenie po błędzie Dockera."
      return 1
    fi
    port="${HM_SITE_DOCKER_PORT:-${port}}"
    proxy_port="${port}"
  fi
  # Static/SPA: opcjonalny build (Node tylko do budowania) + placeholder index.html
  if [[ "${runtime}" == "static" || "${spa_on}" -eq 1 ]]; then
    local home_static ph out_abs src_abs home_abs build_user
    home_static="$(hm_site_home "${domain}")"
    ph="${home_static}/public_html"
    mkdir -p "${ph}"
    if [[ -n "${build_cmd}" ]]; then
      if declare -F hm_site_build_out_ok >/dev/null 2>&1; then
        hm_site_build_out_ok "${build_out}" || {
          hm_err "Nieprawidłowy --out: ${build_out} (tylko względna ścieżka bez ..)."
          return 1
        }
      elif [[ "${build_out}" == /* || "${build_out}" == *..* ]]; then
        hm_err "Nieprawidłowy --out: ${build_out} (tylko względna ścieżka bez ..)."
        return 1
      fi
      hm_info "Build static/SPA: ${build_cmd}"
      build_user="${site_user:-${HM_SITE_USER:-}}"
      if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
        mkdir -p "${home_static}/${build_out}"
        printf '<!doctype html><title>built</title>\n' > "${home_static}/${build_out}/index.html"
        if [[ -n "${HM_SITE_BUILD_LOG:-}" ]]; then
          printf 'runuser -u %s -- bash -lc %s\n' "${build_user:-nobody}" "${build_cmd}" >> "${HM_SITE_BUILD_LOG}"
        fi
      else
        if [[ -n "${build_user}" ]] && command -v runuser >/dev/null 2>&1; then
          runuser -u "${build_user}" -- bash -lc "cd $(printf '%q' "${home_static}") && ${build_cmd}" || {
            [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
            hm_err "Build static/SPA nieudany."
            return 1
          }
        else
          hm_err "Build static/SPA wymaga użytkownika serwisu (--user) i runuser."
          return 1
        fi
      fi
      out_abs="${home_static}/${build_out}"
      # realpath musi zostać pod HOME (bez symlinków wychodzących)
      if command -v realpath >/dev/null 2>&1; then
        src_abs="$(realpath -m "${out_abs}" 2>/dev/null || true)"
        home_abs="$(realpath -m "${home_static}" 2>/dev/null || true)"
        if [[ -z "${src_abs}" || -z "${home_abs}" || "${src_abs}" != "${home_abs}"/* ]]; then
          hm_err "--out poza katalogiem źródeł: ${build_out}"
          return 1
        fi
        if [[ -L "${out_abs}" ]]; then
          hm_err "--out nie może być symlinkiem."
          return 1
        fi
        out_abs="${src_abs}"
      fi
      if [[ -d "${out_abs}" ]]; then
        find "${ph}" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null || true
        cp -a "${out_abs}/." "${ph}/"
        if [[ -n "${build_user}" ]]; then
          chown -R "${build_user}:${build_user}" "${ph}" 2>/dev/null || true
        fi
      fi
    fi
    if [[ ! -f "${ph}/index.html" ]]; then
      printf '%s\n' '<!doctype html><meta charset="utf-8"><title>hmtools</title><h1>OK</h1>' > "${ph}/index.html"
    fi
  fi
  if [[ "${web_on}" -eq 1 ]]; then
    if ! declare -F hm_site_web_provision >/dev/null 2>&1; then
      hm_err "Brak lib/site/web.sh."
      return 1
    fi
    if [[ -z "${vhost_kind}" ]]; then
      case "${runtime}" in
        php) vhost_kind="php-fpm" ;;
        static) vhost_kind="static" ;;
        spa) vhost_kind="spa" ;;
        *) vhost_kind="proxy" ;;
      esac
      if [[ "${preset_app}" == "static" || "${preset_app}" == "spa" ]]; then
        vhost_kind="${preset_app}"
      elif [[ "${preset}" == "static" || "${preset}" == "spa" ]]; then
        vhost_kind="${preset}"
      fi
    fi
    [[ -n "${webserver}" ]] || webserver="nginx"
    if [[ "${vhost_kind}" == "proxy" && -n "${port}" && -z "${proxy_port}" ]]; then
      proxy_port="${port}"
    fi
    if ! _hm_site_tx_run web hm_site_web_provision "${domain}" "${webserver}" "${vhost_kind}" "${proxy_port:-${port:-auto}}" "${web_ssl}" "${yes}" "${php_ver}"; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      hm_err "site new nieudany — cofnięto wdrożenie po błędzie vhosta."
      return 1
    fi
    # Django: location /static|/media po proxy (szablon nie nadpisuje snipetu)
    if [[ "${python_on}" -eq 1 && "${framework:-django}" == "django" ]] \
      && declare -F hm_python_write_vhost >/dev/null 2>&1; then
      hm_python_write_vhost "${domain}" "$(hm_site_home "${domain}")" || true
    fi
  fi
  # Ops w tej samej transakcji (przed COMMIT) — typed undo; błąd krytyczny → rollback TX.
  # Opcjonalny firewall soft-fail jest w hm_site_ops_apply (ostrzeżenie, bez rollbacku).
  if [[ "${ops_on}" -eq 1 ]] && declare -F hm_site_ops_apply >/dev/null 2>&1; then
    if ! hm_site_ops_apply "${domain}" "${ops_cron}" "${ops_cmd}" "${ops_worker}" "${ops_n}" "${ops_health}" "${ops_port}"; then
      [[ -n "${HM_TX_JOURNAL:-}" ]] && hm_tx_rollback "${domain}" || true
      hm_err "site new nieudany — cofnięto wdrożenie po błędzie operacji."
      return 1
    fi
  fi
  if declare -F hm_tx_commit >/dev/null 2>&1 && [[ -n "${HM_TX_JOURNAL:-}" ]]; then
    hm_tx_commit "${domain}" "${HM_SITE_USER:-${site_user:-${domain%%.*}}}" "${runtime}" "${webserver}" "$(hm_site_home "${domain}")/shared/.env" || return 1
  fi
  if [[ -n "${save_profile}" ]]; then
    hm_site_profile_save "${save_profile}" "${domain}" "${preset_app}" "${runtime}" "${db}" "${webserver}" || return 1
  fi
  return 0
}
