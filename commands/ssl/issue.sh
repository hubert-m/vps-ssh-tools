#!/usr/bin/env bash
# ssl issue / hostname / mail / acme-update / diagnose — helpers (tylko Let's Encrypt)

hm_ssl_find_acme() {
  local acme
  for acme in /root/.acme.sh/acme.sh "$(command -v acme.sh 2>/dev/null || true)"; do
    if [[ -n "${acme}" && -x "${acme}" ]]; then
      printf '%s' "${acme}"
      return 0
    fi
  done
  return 1
}

# Adresy IP tego VPS (IPv4 + IPv6) — jedna linia per adres.
hm_ssl_vps_ips() {
  local ip
  while IFS= read -r ip; do
    [[ -n "${ip}" ]] && printf '%s\n' "${ip}"
  done < <(hostname -I 2>/dev/null | tr ' ' '\n' | grep -E '^[0-9a-fA-F:.]+$' || true)
  # fallback: primary default route
  ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}' || true
  ip -6 route get 2606:4700:4700::1111 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}' || true
}

hm_ssl_resolve_a() {
  local host="$1"
  local out=""
  if hm_have_cmd dig; then
    out="$(dig +short A "${host}" 2>/dev/null | grep -E '^[0-9.]+$' || true)"
    out+=$'\n'"$(dig +short AAAA "${host}" 2>/dev/null | grep -E '^[0-9a-fA-F:]+$' || true)"
  elif hm_have_cmd getent; then
    out="$(getent ahosts "${host}" 2>/dev/null | awk '{print $1}' | sort -u || true)"
  fi
  printf '%s\n' "${out}" | awk 'NF && !seen[$0]++'
}

# 0 = DNS OK (przynajmniej jeden A/AAAA = IP VPS); 1 = fail
hm_ssl_precheck_dns() {
  local domain="$1"
  local want found=0 ip hit=0
  local -a vps=() resolved=()

  while IFS= read -r ip; do
    [[ -n "${ip}" ]] && vps+=("${ip}")
  done < <(hm_ssl_vps_ips | awk 'NF && !seen[$0]++')

  if [[ "${#vps[@]}" -eq 0 ]]; then
    hm_warn "DNS pre-check: nie ustalono IP VPS — pomijam porównanie A/AAAA."
    return 0
  fi

  while IFS= read -r ip; do
    [[ -n "${ip}" ]] && resolved+=("${ip}")
  done < <(hm_ssl_resolve_a "${domain}")

  if [[ "${#resolved[@]}" -eq 0 ]]; then
    hm_err "DNS: brak rekordu A/AAAA dla ${domain} (NXDOMAIN / pusty)."
    hm_info "Sprawdź: dns check ${domain}"
    return 1
  fi

  for ip in "${resolved[@]}"; do
    found=1
    for want in "${vps[@]}"; do
      if [[ "${ip}" == "${want}" ]]; then
        hit=1
        break
      fi
    done
  done

  if [[ "${hit}" -eq 0 ]]; then
    hm_err "DNS: ${domain} → $(IFS=', '; echo "${resolved[*]}") nie wskazuje na ten VPS ($(IFS=', '; echo "${vps[*]}"))."
    hm_info "Sprawdź: dns check ${domain}"
    return 1
  fi
  hm_ok "DNS: ${domain} wskazuje na ten VPS."
  return 0
}

# HTTP-01 smoke: plik w docroot/.well-known/acme-challenge/ (jako user strony gdy możliwe).
hm_ssl_precheck_http() {
  local domain="$1"
  local docroot="${2:-}"
  local user="${3:-}"
  local token="hmtools-acme-precheck-$$"
  local challenge_dir challenge_file url rc=0

  if [[ -z "${docroot}" || ! -d "${docroot}" ]]; then
    hm_warn "HTTP pre-check: brak docroot — pomijam."
    return 0
  fi

  challenge_dir="${docroot}/.well-known/acme-challenge"
  challenge_file="${challenge_dir}/${token}"
  url="http://${domain}/.well-known/acme-challenge/${token}"

  if [[ -n "${user}" ]] && id "${user}" >/dev/null 2>&1 && hm_have_cmd runuser; then
    runuser -u "${user}" -- mkdir -p "${challenge_dir}" 2>/dev/null \
      || mkdir -p "${challenge_dir}" 2>/dev/null || true
    if ! printf '%s\n' "hmtools-ok" | runuser -u "${user}" -- tee "${challenge_file}" >/dev/null 2>&1; then
      printf '%s\n' "hmtools-ok" > "${challenge_file}" 2>/dev/null || {
        hm_warn "HTTP pre-check: nie zapisano pliku challenge w ${challenge_dir}."
        return 0
      }
      chown "${user}:${user}" "${challenge_file}" 2>/dev/null || true
    fi
  else
    mkdir -p "${challenge_dir}" 2>/dev/null || true
    printf '%s\n' "hmtools-ok" > "${challenge_file}" 2>/dev/null || {
      hm_warn "HTTP pre-check: nie zapisano pliku challenge."
      return 0
    }
  fi

  if hm_have_cmd curl; then
    if curl -fsS --max-time 8 "${url}" 2>/dev/null | grep -q 'hmtools-ok'; then
      hm_ok "HTTP: ${url} dostępny."
    else
      hm_err "HTTP: challenge niedostępny pod ${url} (port 80 / rewrite / firewall?)."
      rc=1
    fi
  else
    hm_warn "HTTP pre-check: brak curl — pomijam."
  fi

  rm -f "${challenge_file}" 2>/dev/null || true
  return "${rc}"
}

hm_ssl_docroot_for_domain() {
  local domain="$1"
  local row docroot
  if [[ -n "${HM_SITE_DOCROOT:-}" && "${HM_SITE_DOMAIN:-}" == "${domain}" && -d "${HM_SITE_DOCROOT}" ]]; then
    printf '%s' "${HM_SITE_DOCROOT}"
    return 0
  fi
  row="$(hm_resolve_site_paths "${domain}" 2>/dev/null || true)"
  if [[ -n "${row}" ]]; then
    IFS=$'\t' read -r _ _ docroot _ <<<"${row}"
    docroot="$(hm_tsv_unfield "${docroot}")"
    if [[ -n "${docroot}" && -d "${docroot}" ]]; then
      printf '%s' "${docroot}"
      return 0
    fi
  fi
  if [[ -d "/home/${domain}/public_html" ]]; then
    printf '%s' "/home/${domain}/public_html"
    return 0
  fi
  return 1
}

hm_ssl_user_for_domain() {
  local domain="$1"
  local row rest user
  if [[ -n "${HM_SITE_USER:-}" && "${HM_SITE_DOMAIN:-}" == "${domain}" ]]; then
    printf '%s' "${HM_SITE_USER}"
    return 0
  fi
  row="$(hm_resolve_site_paths "${domain}" 2>/dev/null || true)"
  if [[ -n "${row}" ]]; then
    IFS=$'\t' read -r _ _ _ _ _ _ rest <<<"${row}"
    user="$(hm_tsv_unfield "${rest%%|*}")"
    [[ -n "${user}" ]] && { printf '%s' "${user}"; return 0; }
  fi
  return 1
}

# Aliasów domeny (www + CP childdomains / OLS aliases) — jedna nazwa na linię.
hm_ssl_aliases_for_domain() {
  local domain="$1"
  local q a
  printf 'www.%s\n' "${domain}"
  if [[ "${PANEL:-}" == "cyberpanel" ]]; then
    q="$(hm_sql_quote "${domain}")"
    while IFS= read -r a; do
      [[ -n "${a}" && "${a}" != "${domain}" ]] && printf '%s\n' "${a}"
    done < <(hm_mysql_exec cyberpanel -N -e "
SELECT c.domain FROM websiteFunctions_childdomains c
INNER JOIN websiteFunctions_websites w ON c.master_id = w.id
WHERE w.domain = ${q};
" 2>/dev/null || true)
  fi
}

# Przetłumacz log ACME / komunikat na przyczynę (stdout).
hm_ssl_parse_acme_error() {
  local text="${1:-}"
  local lower
  lower="$(printf '%s' "${text}" | tr '[:upper:]' '[:lower:]')"
  case "${lower}" in
    *rate\ limit*|*too\ many\ certificates*|*429*)
      echo "Rate limit Let's Encrypt — odczekaj lub użyj staging / innego konta ACME."
      ;;
    *nxdomain*|*no\ such\ host*|*dns\ problem*|*servfail*)
      echo "Problem DNS (NXDOMAIN/SERVFAIL) — sprawdź A/AAAA i propagację."
      ;;
    *timeout*|*timed\ out*|*connection\ timed*)
      echo "Timeout ACME — port 80/443 lub DNS API niedostępne z zewnątrz."
      ;;
    *404*|*invalid\ response*|*unauthorized*|*http-01*)
      echo "HTTP-01 challenge failed (404/invalid) — .well-known, rewrite, Cloudflare proxy, firewall."
      ;;
    *caa*)
      echo "CAA blokuje wydanie — dodaj record CAA dla Let's Encrypt lub usuń blokujący."
      ;;
    *connection\ refused*|*firewall*)
      echo "Połączenie odrzucone — sprawdź firewall / listen :80."
      ;;
    *)
      if [[ -n "${text}" ]]; then
        echo "Nieznany błąd ACME — zobacz pełny log (ssl diagnose)."
      else
        echo "Brak treści błędu w logu."
      fi
      ;;
  esac
}

hm_ssl_acme_log_paths() {
  local domain="$1"
  local d
  for d in \
    "/root/.acme.sh/${domain}" \
    "/root/.acme.sh/${domain}_ecc" \
    "/root/.acme.sh"
  do
    [[ -d "${d}" ]] || continue
    find "${d}" -maxdepth 2 -type f \( -name '*.log' -o -name 'acme.log' -o -name "${domain}.log" \) 2>/dev/null
  done
  [[ -f /var/log/letsencrypt/letsencrypt.log ]] && echo /var/log/letsencrypt/letsencrypt.log
}

# Załaduj env DNS API z typowych lokalizacji CyberPanel / plików użytkownika (bez echo sekretów).
hm_ssl_load_dns_provider_env() {
  local provider="$1"
  local f
  case "${provider}" in
    pdns|powerdns)
      for f in \
        /root/.acme.sh/account.conf \
        /home/cyberpanel/.pdns_acme.env \
        /etc/cyberpanel/pdns_acme.env \
        "${HMTOOLS_ROOT:-}/etc/pdns_acme.env"
      do
        [[ -f "${f}" ]] || continue
        # shellcheck disable=SC1090
        set -a
        # tylko znane klucze — nie źródłuj całego pliku z dowolnym kodem
        while IFS= read -r line || [[ -n "${line}" ]]; do
          case "${line}" in
            PDNS_Url=*|PDNS_ServerId=*|PDNS_Token=*|PDNS_Ttl=*|SAVED_PDNS_*)
              # shellcheck disable=SC2163
              export "${line%%=*}=${line#*=}"
              ;;
          esac
        done < "${f}"
        set +a
      done
      if [[ -z "${PDNS_Url:-}${PDNS_Token:-}" ]]; then
        # CyberPanel często trzyma token PowerDNS lokalnie
        if [[ -f /etc/pdns/pdns.conf ]]; then
          local api_key
          api_key="$(grep -E '^api-key=' /etc/pdns/pdns.conf 2>/dev/null | head -1 | cut -d= -f2- || true)"
          if [[ -n "${api_key}" ]]; then
            export PDNS_Url="${PDNS_Url:-http://127.0.0.1:8081}"
            export PDNS_ServerId="${PDNS_ServerId:-localhost}"
            export PDNS_Token="${api_key}"
            export PDNS_Ttl="${PDNS_Ttl:-60}"
          fi
        fi
      fi
      [[ -n "${PDNS_Url:-}" && -n "${PDNS_Token:-}" ]]
      ;;
    cf|cloudflare)
      for f in \
        /root/.acme.sh/account.conf \
        /home/cyberpanel/.cloudflare_acme.env \
        /etc/cyberpanel/cloudflare_acme.env
      do
        [[ -f "${f}" ]] || continue
        while IFS= read -r line || [[ -n "${line}" ]]; do
          case "${line}" in
            CF_Token=*|CF_Key=*|CF_Email=*|CF_Account_ID=*|SAVED_CF_*)
              # shellcheck disable=SC2163
              export "${line%%=*}=${line#*=}"
              ;;
          esac
        done < "${f}"
      done
      [[ -n "${CF_Token:-}" || ( -n "${CF_Key:-}" && -n "${CF_Email:-}" ) ]]
      ;;
    *)
      return 1
      ;;
  esac
}

hm_ssl_le_root() {
  printf '%s' "${HM_SSL_LE_ROOT:-/etc/letsencrypt}"
}

# acme.sh robi [ "$LOG_LEVEL" -ge N ] i [ "$DEBUG" -ge N ].
# hmtools trzyma LOG_LEVEL=INFO, CyberPanel/Python wpuszcza DEBUG=False
# (env albo /root/.acme.sh/account.conf) → „integer expression expected” i renew pada.
hm_ssl_acme_sanitize_conf_file() {
  local f="$1" tmp line val drop=0
  [[ -n "${f}" && -f "${f}" && ! -L "${f}" ]] || return 0
  tmp="$(mktemp "${TMP_DIR:-/tmp}/hmtools-acme-conf.XXXXXX")"
  while IFS= read -r line || [[ -n "${line}" ]]; do
    case "${line}" in
      LOG_LEVEL=*|DEBUG=*|SYS_LOG=*|export\ LOG_LEVEL=*|export\ DEBUG=*|export\ SYS_LOG=*)
        val="${line#*=}"
        val="${val//[\"\'[:space:]]/}"
        if [[ ! "${val}" =~ ^[0-9]+$ ]]; then
          hm_warn "acme.sh: usuwam nienumeryczne ${line%%=*} z ${f} (${val:-puste})."
          drop=1
          continue
        fi
        ;;
    esac
    printf '%s\n' "${line}" >> "${tmp}"
  done < "${f}"
  if [[ "${drop}" -eq 1 ]]; then
    cat "${tmp}" > "${f}"
  fi
  rm -f "${tmp}"
}

# acme.sh porównuje LOG_LEVEL/DEBUG/SYS_LOG liczbowo.
# Tekst z hmtools (INFO) i CyberPanel (False) zamieniamy na liczby w środowisku dziecka.
# LOG_LEVEL tekstowe → 3, żeby na terminalu zostało więcej logu (błędy i ostrzeżenia), nie mniej.
# Wartości hmtools w tej powłoce zostają.
hm_ssl_acme_env_prefix() {
  HM_SSL_ENV_PREFIX=()
  local d
  if [[ -n "${LOG_LEVEL:-}" && ! "${LOG_LEVEL}" =~ ^[0-9]+$ ]]; then
    HM_SSL_ENV_PREFIX+=(LOG_LEVEL=3)
  fi
  if [[ -n "${DEBUG:-}" && ! "${DEBUG}" =~ ^[0-9]+$ ]]; then
    d="$(printf '%s' "${DEBUG}" | tr '[:upper:]' '[:lower:]')"
    case "${d}" in
      true|yes|on) HM_SSL_ENV_PREFIX+=(DEBUG=2) ;;
      *) HM_SSL_ENV_PREFIX+=(DEBUG=0) ;;
    esac
  fi
  if [[ -n "${SYS_LOG:-}" && ! "${SYS_LOG}" =~ ^[0-9]+$ ]]; then
    HM_SSL_ENV_PREFIX+=(SYS_LOG=0)
  fi
}

# stdout/stderr dziecka idą na terminal (do potoku tylko stdout). Nie używać hm_run.
hm_ssl_exec() {
  hm_ssl_acme_env_prefix
  if [[ "${#HM_SSL_ENV_PREFIX[@]}" -gt 0 ]]; then
    env "${HM_SSL_ENV_PREFIX[@]}" "$@"
  else
    "$@"
  fi
}

hm_ssl_run() {
  hm_ssl_acme_env_prefix
  if [[ "${#HM_SSL_ENV_PREFIX[@]}" -gt 0 ]]; then
    hm_run env "${HM_SSL_ENV_PREFIX[@]}" "$@"
  else
    hm_run "$@"
  fi
}

# CyberPanel: open(fullchain, 'r') w UTF-8. Bajt spoza ASCII (np. 0xe4) przerywa
# odczyt daty, zanim OpenSSL zobaczy PEM. Przepisujemy certyfikaty na czysty PEM.
hm_ssl_rewrite_pem_utf8() {
  local f="$1" tmp
  [[ -f "${f}" ]] || return 0
  if iconv -f UTF-8 -t UTF-8 < "${f}" >/dev/null 2>&1; then
    return 0
  fi
  tmp="$(mktemp "${TMP_DIR:-/tmp}/hmtools-pem.XXXXXX")"
  local err
  err="$(mktemp "${TMP_DIR:-/tmp}/hmtools-pem.XXXXXX.err")"
  if openssl crl2pkcs7 -nocrl -certfile "${f}" 2>"${err}" \
      | openssl pkcs7 -print_certs > "${tmp}" 2>>"${err}" \
      && [[ -s "${tmp}" ]]; then
    cat "${tmp}" > "${f}"
    hm_warn "Przepisano ${f} na czysty PEM (znak spoza UTF-8 psuł odczyt daty w CyberPanel)."
  else
    hm_warn "${f} nie jest poprawnym UTF-8 PEM — CyberPanel może pominąć sprawdzenie daty."
    if [[ -s "${err}" ]]; then
      cat "${err}" >&2
    fi
  fi
  rm -f "${tmp}" "${err}"
}

hm_ssl_acme_prepare() {
  local domain="${1:-}" le
  hm_ssl_acme_sanitize_conf_file "${HM_SSL_ACME_HOME:-/root/.acme.sh}/account.conf"
  if [[ -n "${domain}" ]]; then
    hm_ssl_acme_sanitize_conf_file "${HM_SSL_ACME_HOME:-/root/.acme.sh}/${domain}/${domain}.conf"
    hm_ssl_acme_sanitize_conf_file "${HM_SSL_ACME_HOME:-/root/.acme.sh}/${domain}_ecc/${domain}.conf"
    le="$(hm_ssl_le_root)"
    hm_ssl_rewrite_pem_utf8 "${le}/live/${domain}/fullchain.pem"
    hm_ssl_rewrite_pem_utf8 "${le}/live/${domain}/cert.pem"
  fi
}

# Przed issueSSL / acme: usuń ścieżki LE, gdy obecny cert jest self-signed.
hm_ssl_purge_le_dirs() {
  local domain="${1:-}" le_root="" p
  [[ -n "${domain}" ]] || return 1
  if declare -F hm_is_valid_domain >/dev/null 2>&1; then
    hm_is_valid_domain "${domain}" || return 1
  else
    [[ "${domain}" =~ ^[A-Za-z0-9._-]+$ ]] || return 1
  fi
  case "${domain}" in
    *..*|*/*|*\\*|.*" "*|*" ".*) return 1 ;;
  esac
  le_root="$(hm_ssl_le_root)"
  # Tylko dokładna nazwa domeny (nie prefiks a.pl → a.pl.bak); symlink katalogu = rm linku.
  for p in "live/${domain}" "archive/${domain}"; do
    if [[ -L "${le_root}/${p}" ]]; then
      rm -f -- "${le_root}/${p}"
    elif [[ -e "${le_root}/${p}" ]]; then
      rm -rf -- "${le_root}/${p}"
    fi
  done
  rm -f -- "${le_root}/renewal/${domain}"
  rm -f -- "${le_root}/renewal/${domain}.conf"
  return 0
}

hm_ssl_clear_self_signed_before_issue() {
  # Uwaga: nie nazywaj lokalnych zmiennych jak le/root używanych w stubach testów
  # (bash ma dynamiczny scope — zasłoniłyby ${le} w hm_ssl_paths_for_domain).
  local domain="${1:-}" cert="" le_fullchain="" le_root=""
  [[ -n "${domain}" ]] || return 0
  le_root="$(hm_ssl_le_root)"
  if declare -F hm_ssl_paths_for_domain >/dev/null 2>&1; then
    cert="$(hm_ssl_paths_for_domain "${domain}" 2>/dev/null || true)"
  fi
  le_fullchain="${le_root}/live/${domain}/fullchain.pem"
  if [[ -z "${cert}" && -f "${le_fullchain}" ]]; then
    cert="${le_fullchain}"
  fi
  if [[ -z "${cert}" || ! -f "${cert}" ]]; then
    return 0
  fi
  if ! declare -F hm_ssl_is_self_signed >/dev/null 2>&1; then
    return 0
  fi
  if ! hm_ssl_is_self_signed "${cert}"; then
    if [[ -f "${le_fullchain}" && "${cert}" != "${le_fullchain}" ]] && hm_ssl_is_self_signed "${le_fullchain}"; then
      :
    else
      return 0
    fi
  fi
  hm_info "Certyfikat self-signed — czyszczę ${le_root}/{live,archive,renewal}/${domain} przed issueSSL."
  hm_ssl_purge_le_dirs "${domain}" || {
    hm_err "Nie udało się wyczyścić starych ścieżek Let's Encrypt dla ${domain}."
    return 1
  }
  return 0
}

hm_ssl_issue_via_cyberpanel() {
  local domain="$1"
  local mode="${2:-domain}" # domain|hostname|mail
  hm_have_cmd cyberpanel || return 1
  case "${mode}" in
    domain)
      hm_ssl_clear_self_signed_before_issue "${domain}" || return 1
      hm_ssl_acme_prepare "${domain}"
      hm_info "CyberPanel: issueSSL --domainName ${domain}"
      hm_ssl_run cyberpanel issueSSL --domainName "${domain}"
      ;;
    hostname)
      hm_ssl_acme_prepare "${domain}"
      hm_info "CyberPanel: hostNameSSL --domainName ${domain}"
      hm_ssl_run cyberpanel hostNameSSL --domainName "${domain}"
      ;;
    mail)
      hm_ssl_acme_prepare "${domain}"
      hm_info "CyberPanel: mailServerSSL --domainName ${domain}"
      hm_ssl_run cyberpanel mailServerSSL --domainName "${domain}"
      ;;
    selfsigned|self-signed|self)
      hm_err "Self-signed jest wyłączone. Użyj: ssl issue ${domain}"
      return 1
      ;;
    *)
      return 1
      ;;
  esac
}

hm_ssl_issue_via_acme_webroot() {
  local domain="$1"
  local webroot="$2"
  shift 2
  local -a names=("${domain}") extra
  local acme n rc
  for extra in "$@"; do
    [[ -n "${extra}" && "${extra}" != "${domain}" ]] && names+=("${extra}")
  done
  acme="$(hm_ssl_find_acme)" || return 1
  [[ -n "${webroot}" && -d "${webroot}" ]] || return 1
  mkdir -p "/etc/letsencrypt/live/${domain}" 2>/dev/null || true
  hm_ssl_acme_prepare "${domain}"
  hm_ssl_run "${acme}" --set-default-ca --server letsencrypt \
    || hm_warn "acme.sh --set-default-ca nieudane — szczegóły powyżej, idę dalej."
  local -a args=(--issue --force -w "${webroot}"
    --cert-file "/etc/letsencrypt/live/${domain}/cert.pem"
    --key-file "/etc/letsencrypt/live/${domain}/privkey.pem"
    --fullchain-file "/etc/letsencrypt/live/${domain}/fullchain.pem")
  for n in "${names[@]}"; do
    args+=(-d "${n}")
  done
  set +e
  hm_ssl_run "${acme}" "${args[@]}"
  rc=$?
  set -e
  # jeśli www/alias padł — retry tylko apex
  if [[ "${rc}" -ne 0 && "${#names[@]}" -gt 1 ]]; then
    hm_warn "acme.sh z aliasami nieudane — retry tylko ${domain}."
    set +e
    hm_ssl_run "${acme}" --issue --force -d "${domain}" -w "${webroot}" \
      --cert-file "/etc/letsencrypt/live/${domain}/cert.pem" \
      --key-file "/etc/letsencrypt/live/${domain}/privkey.pem" \
      --fullchain-file "/etc/letsencrypt/live/${domain}/fullchain.pem"
    rc=$?
    set -e
  fi
  return "${rc}"
}

hm_ssl_issue_via_acme_dns() {
  local domain="$1"
  local provider="$2" # pdns|cloudflare
  local acme dns_hook rc wild="*.${domain}"
  acme="$(hm_ssl_find_acme)" || {
    hm_err "Brak acme.sh — wymagany do wildcard DNS-01."
    return 1
  }
  case "${provider}" in
    pdns|powerdns)
      hm_ssl_load_dns_provider_env pdns || {
        hm_err "Brak konfiguracji PowerDNS API (PDNS_Url / PDNS_Token). Ustaw env lub /etc/pdns/pdns.conf api-key."
        return 1
      }
      dns_hook="dns_pdns"
      ;;
    cf|cloudflare)
      hm_ssl_load_dns_provider_env cloudflare || {
        hm_err "Brak konfiguracji Cloudflare (CF_Token lub CF_Key+CF_Email)."
        return 1
      }
      dns_hook="dns_cf"
      ;;
    *)
      hm_err "Nieznany provider DNS: ${provider} (oczekiwano pdns|cloudflare)."
      return 1
      ;;
  esac
  mkdir -p "/etc/letsencrypt/live/${domain}" 2>/dev/null || true
  hm_ssl_acme_prepare "${domain}"
  hm_ssl_exec "${acme}" --set-default-ca --server letsencrypt \
    || hm_warn "acme.sh --set-default-ca nieudane — szczegóły powyżej, idę dalej."
  set +e
  hm_ssl_run "${acme}" --issue --force --dns "${dns_hook}" \
    -d "${domain}" -d "${wild}" \
    --cert-file "/etc/letsencrypt/live/${domain}/cert.pem" \
    --key-file "/etc/letsencrypt/live/${domain}/privkey.pem" \
    --fullchain-file "/etc/letsencrypt/live/${domain}/fullchain.pem"
  rc=$?
  set -e
  return "${rc}"
}

hm_ssl_self_signed_openssl() {
  # Zachowane tylko jako stub — hmtools nigdy nie wydaje self-signed.
  hm_err "Self-signed jest wyłączone. Użyj: ssl issue ${1:-}"
  return 1
}

hm_ssl_acme_bin() {
  local acme
  acme="$(hm_ssl_find_acme 2>/dev/null || true)"
  if [[ -n "${acme}" ]]; then
    printf '%s' "${acme}"
    return 0
  fi
  if [[ -x /root/.acme.sh/acme.sh ]]; then
    printf '%s' /root/.acme.sh/acme.sh
    return 0
  fi
  return 1
}

hm_ssl_acme_set_letsencrypt() {
  local acme="${1:-}"
  [[ -n "${acme}" && -x "${acme}" ]] || return 1
  "${acme}" --set-default-ca --server letsencrypt
}

# --- komendy ---

cmd_ssl_issue() {
  local domain="" with_www=0 with_aliases=0 wildcard=0 dns_provider=""
  local -a raw=("$@")
  local i=0 a
  while [[ "${i}" -lt "${#raw[@]}" ]]; do
    a="${raw[i]}"
    case "${a}" in
      --with-www) with_www=1 ;;
      --aliases) with_aliases=1 ;;
      --wildcard) wildcard=1 ;;
      --dns)
        i=$((i + 1))
        dns_provider="${raw[i]:-}"
        if [[ -z "${dns_provider}" || "${dns_provider}" == -* ]]; then
          hm_err "Użycie: --dns pdns|cloudflare"
          return 1
        fi
        ;;
      --dns=*)
        dns_provider="${a#--dns=}"
        ;;
      -*)
        hm_err "Nieznana flaga: ${a}"
        hm_info "Użycie: ssl issue [domena] [--with-www] [--aliases] | --wildcard --dns pdns|cloudflare"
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
    i=$((i + 1))
  done

  domain="${domain:-${HM_SITE_DOMAIN:-}}"
  [[ -n "${domain}" ]] || {
    hm_err "Użycie: ssl issue <domena> [--with-www] [--aliases]  |  ssl issue <domena> --wildcard --dns pdns|cloudflare"
    return 1
  }
  if ! hm_is_valid_domain "${domain}"; then
    hm_err "Nieprawidłowa domena: ${domain}"
    return 1
  fi
  # exact match jeśli strona lokalna
  local resolved
  resolved="$(hm_find_site_by_arg_exact "${domain}" 2>/dev/null || true)"
  [[ -n "${resolved}" ]] && domain="${resolved}"

  if [[ "${wildcard}" -eq 1 ]]; then
    [[ -n "${dns_provider}" ]] || {
      hm_err "Wildcard wymaga --dns pdns|cloudflare."
      return 1
    }
    if ! hm_confirm_plan "ssl issue --wildcard — ${domain}" \
      "Wydanie certyfikatu wildcard *.${domain} przez DNS-01 (${dns_provider})." \
      "Pre-check strefy DNS (apex A/AAAA → ten VPS, jeśli możliwe)" \
      "acme.sh --dns dla ${domain} + *.${domain}" \
      "Zapis /etc/letsencrypt/live/${domain}/ + ols reload"; then
      return 1
    fi
    hm_ssl_precheck_dns "${domain}" || hm_warn "DNS apex nieidealny — kontynuuję wildcard (TXT w strefie)."
    if hm_ssl_issue_via_acme_dns "${domain}" "${dns_provider}"; then
      hm_ols_reload_soft || hm_warn "ols reload nieudany"
      hm_ok "Wildcard SSL dla ${domain} / *.${domain}."
      hm_print_site_ssl "${domain}" 2>/dev/null || true
      return 0
    fi
    hm_err "Nie udało się wydać wildcard dla ${domain}."
    cmd_ssl_diagnose "${domain}" || true
    return 1
  fi

  local docroot user
  docroot="$(hm_ssl_docroot_for_domain "${domain}" 2>/dev/null || true)"
  user="$(hm_ssl_user_for_domain "${domain}" 2>/dev/null || true)"

  local -a plan_names=("${domain}")
  local -a extras=()
  if [[ "${with_www}" -eq 1 || "${with_aliases}" -eq 1 ]]; then
    extras+=("www.${domain}")
  fi
  if [[ "${with_aliases}" -eq 1 ]]; then
    local al
    while IFS= read -r al; do
      [[ -n "${al}" && "${al}" != "${domain}" && "${al}" != "www.${domain}" ]] && extras+=("${al}")
    done < <(hm_ssl_aliases_for_domain "${domain}")
  fi
  # uniq extras
  local e seen="|${domain}|"
  for e in "${extras[@]:-}"; do
    [[ "${seen}" == *"|${e}|"* ]] && continue
    seen+="${e}|"
    plan_names+=("${e}")
  done

  local names_csv
  names_csv="$(IFS=', '; echo "${plan_names[*]}")"

  if ! hm_confirm_plan "ssl issue — ${domain}" \
    "Wydanie certyfikatu Let's Encrypt (HTTP-01)." \
    "Pre-check DNS A/AAAA → IP VPS dla: ${names_csv}" \
    "Pre-check HTTP .well-known w ${docroot:-?}" \
    "Przy self-signed: usunięcie /etc/letsencrypt/{live,archive,renewal}/${domain}" \
    "cyberpanel issueSSL / acme.sh --issue" \
    "ols reload"; then
    return 1
  fi

  local d
  for d in "${plan_names[@]}"; do
    hm_ssl_precheck_dns "${d}" || {
      hm_err "Pre-check DNS nieudany — przerywam przed ACME (oszczędność limitów LE)."
      hm_info "Sprawdź: dns check ${d}"
      return 1
    }
  done
  hm_ssl_precheck_http "${domain}" "${docroot}" "${user}" || {
    hm_err "Pre-check HTTP nieudany — przerywam przed ACME."
    return 1
  }

  local ok=0
  if hm_ssl_issue_via_cyberpanel "${domain}" domain; then
    ok=1
    hm_ok "cyberpanel issueSSL OK."
  else
    hm_warn "cyberpanel issueSSL niedostępne/nieudane — próbuję acme.sh."
  fi

  if [[ "${ok}" -eq 0 ]]; then
    if [[ -z "${docroot}" ]]; then
      hm_err "Brak docroot dla acme.sh HTTP-01."
      return 1
    fi
    # Gdy cyberpanel nie był dostępny — i tak wyczyść self-signed przed acme.
    hm_ssl_clear_self_signed_before_issue "${domain}" || return 1
    local -a more=()
    for e in "${plan_names[@]}"; do
      [[ "${e}" != "${domain}" ]] && more+=("${e}")
    done
    if hm_ssl_issue_via_acme_webroot "${domain}" "${docroot}" "${more[@]:-}"; then
      ok=1
      hm_ok "acme.sh issue OK."
    fi
  fi

  if [[ "${ok}" -eq 0 ]]; then
    hm_err "Nie udało się wydać SSL dla ${domain}."
    cmd_ssl_diagnose "${domain}" || true
    return 1
  fi

  hm_ols_reload_soft || hm_warn "ols reload nieudany — zrób ręcznie: ols reload"
  echo
  hm_print_site_ssl "${domain}"
}

cmd_ssl_hostname() {
  local host="${1:-}"
  if [[ -z "${host}" ]]; then
    host="$(hostname -f 2>/dev/null || hostname 2>/dev/null || true)"
  fi
  [[ -n "${host}" ]] || { hm_err "Użycie: ssl hostname [fqdn]"; return 1; }
  if ! hm_is_valid_domain "${host}"; then
    hm_err "Nieprawidłowy hostname: ${host}"
    return 1
  fi

  if ! hm_have_cmd cyberpanel && ! hm_ssl_find_acme >/dev/null; then
    hm_err "Brak cyberpanel i acme.sh — nie wydam certyfikatu hostname."
    return 1
  fi

  if ! hm_confirm_plan "ssl hostname — ${host}" \
    "Certyfikat SSL dla hostname panelu (zwykle :8090)." \
    "Pre-check DNS A/AAAA → ten VPS" \
    "cyberpanel hostNameSSL (lub acme.sh HTTP-01)" \
    "ols reload / restart panelu wg CyberPanel"; then
    return 1
  fi

  hm_ssl_precheck_dns "${host}" || {
    hm_err "Pre-check DNS nieudany — przerywam."
    return 1
  }

  if hm_ssl_issue_via_cyberpanel "${host}" hostname; then
    hm_ok "hostNameSSL OK."
    hm_print_site_ssl "${host}" 2>/dev/null || true
    return 0
  fi

  local docroot
  docroot="$(hm_ssl_docroot_for_domain "${host}" 2>/dev/null || true)"
  [[ -z "${docroot}" && -d /usr/local/lsws/Example/html ]] && docroot="/usr/local/lsws/Example/html"
  if [[ -n "${docroot}" ]] && hm_ssl_issue_via_acme_webroot "${host}" "${docroot}"; then
    hm_ols_reload_soft || true
    hm_ok "Certyfikat hostname przez acme.sh."
    hm_print_site_ssl "${host}" 2>/dev/null || true
    return 0
  fi
  hm_err "Nie udało się wydać SSL dla hostname ${host}."
  cmd_ssl_diagnose "${host}" || true
  return 1
}

cmd_ssl_mail() {
  local domain="${1:-${HM_SITE_DOMAIN:-}}"
  [[ -n "${domain}" ]] || { hm_err "Użycie: ssl mail <domena>"; return 1; }
  if ! hm_is_valid_domain "${domain}"; then
    hm_err "Nieprawidłowa domena: ${domain}"
    return 1
  fi
  local resolved
  resolved="$(hm_find_site_by_arg_exact "${domain}" 2>/dev/null || true)"
  [[ -n "${resolved}" ]] && domain="${resolved}"

  local mail_host="mail.${domain}"
  if ! hm_have_cmd cyberpanel; then
    hm_err "ssl mail wymaga CyberPanel (mailServerSSL) — panel nie wykryty."
    return 1
  fi

  if ! hm_confirm_plan "ssl mail — ${domain}" \
    "Certyfikat SSL dla poczty (Postfix/Dovecot / mail.${domain})." \
    "Pre-check DNS dla ${mail_host} (i apex)" \
    "cyberpanel mailServerSSL --domainName ${domain}" \
    "Bez globalnego restartu usług innych domen"; then
    return 1
  fi

  hm_ssl_precheck_dns "${domain}" || hm_warn "DNS apex problematyczny."
  hm_ssl_precheck_dns "${mail_host}" || {
    hm_err "Pre-check DNS dla ${mail_host} nieudany — przerywam przed ACME."
    return 1
  }

  if hm_ssl_issue_via_cyberpanel "${domain}" mail; then
    hm_ok "mailServerSSL OK."
    if hm_ssl_paths_for_domain "${mail_host}" >/dev/null 2>&1; then
      hm_print_site_ssl "${mail_host}"
    elif hm_ssl_paths_for_domain "${domain}" >/dev/null 2>&1; then
      hm_print_site_ssl "${domain}"
    else
      hm_info "Certyfikat mail wydany — sprawdź ścieżki Postfix/Dovecot w panelu."
    fi
    return 0
  fi
  hm_err "mailServerSSL nieudane dla ${domain}."
  cmd_ssl_diagnose "${domain}" || true
  return 1
}

cmd_ssl_self_signed() {
  local domain="${1:-${HM_SITE_DOMAIN:-}}"
  hm_err "hmtools nie wydaje certyfikatów self-signed — tylko Let's Encrypt."
  if [[ -n "${domain}" ]]; then
    hm_info "Zamień: ssl issue ${domain}"
  else
    hm_info "Zamień: ssl issue <domena>"
  fi
  hm_info "Klient ACME: ssl acme-update"
  return 1
}

cmd_ssl_acme_update() {
  local yes=0 a acme="" get_url="https://get.acme.sh"
  for a in "$@"; do
    case "${a}" in
      --yes|-y) yes=1 ;;
      help|-h|--help)
        hm_info "Użycie: ssl acme-update [--yes]"
        hm_info "Instaluje/odświeża acme.sh i ustawia domyślne CA na Let's Encrypt."
        return 0
        ;;
      *)
        hm_err "Nieznana flaga: ${a}"
        return 1
        ;;
    esac
  done
  if [[ "${yes}" -eq 1 ]]; then
    hm_confirm_plan "ssl acme-update" \
      "Pobranie instalatora z get.acme.sh i ustawienie CA Let's Encrypt." \
      --yes \
      "wget -O - ${get_url} | sh" \
      "acme.sh --set-default-ca --server letsencrypt" || return 1
  else
    hm_confirm_plan "ssl acme-update" \
      "Pobranie instalatora z get.acme.sh i ustawienie CA Let's Encrypt." \
      "wget -O - ${get_url} | sh" \
      "acme.sh --set-default-ca --server letsencrypt" || return 1
  fi

  if [[ "${HMTOOLS_TEST:-}" == "1" ]]; then
    printf 'acme-update\tok\n'
    return 0
  fi

  if ! hm_have_cmd wget && ! hm_have_cmd curl; then
    hm_err "Brak wget i curl — nie mogę pobrać get.acme.sh."
    return 1
  fi

  if hm_have_cmd wget; then
    if ! wget -O - "${get_url}" | sh; then
      hm_err "Instalacja/aktualizacja acme.sh nie powiodła się."
      return 1
    fi
  else
    if ! curl -fsSL "${get_url}" | sh; then
      hm_err "Instalacja/aktualizacja acme.sh nie powiodła się."
      return 1
    fi
  fi

  # shellcheck disable=SC1090
  [[ -f /root/.bashrc ]] && source /root/.bashrc 2>/dev/null || true
  # shellcheck disable=SC1090
  [[ -f /root/.acme.sh/acme.sh.env ]] && source /root/.acme.sh/acme.sh.env 2>/dev/null || true

  acme="$(hm_ssl_acme_bin 2>/dev/null || true)"
  if [[ -z "${acme}" ]]; then
    hm_err "Brak acme.sh po instalacji (oczekiwano /root/.acme.sh/acme.sh)."
    return 1
  fi
  if ! hm_ssl_acme_set_letsencrypt "${acme}"; then
    hm_err "Nie ustawiono domyślnego CA Let's Encrypt."
    return 1
  fi
  hm_ok "acme.sh gotowy (${acme}), CA: Let's Encrypt."
}

cmd_ssl_diagnose() {
  local domain="${1:-${HM_SITE_DOMAIN:-}}"
  [[ -n "${domain}" ]] || { hm_err "Użycie: ssl diagnose [domena]"; return 1; }
  if ! hm_is_valid_domain "${domain}"; then
    hm_err "Nieprawidłowa domena: ${domain}"
    return 1
  fi

  echo "${C_BOLD}Diagnostyka SSL / ACME — ${domain}${C_RESET}"
  echo

  local cert status days
  cert="$(hm_ssl_paths_for_domain "${domain}" 2>/dev/null || true)"
  if [[ -n "${cert}" ]]; then
    status="$(hm_ssl_status "${cert}")"
    days="$(hm_ssl_days_left "${cert}" 2>/dev/null || echo "?")"
    echo "  Cert   : ${cert}"
    echo "  Status : ${status} (dni: ${days})"
    echo "  Expiry : $(hm_ssl_expiry "${cert}")"
  else
    hm_warn "Brak lokalnego certyfikatu dla ${domain}."
  fi
  echo

  hm_info "DNS…"
  hm_ssl_precheck_dns "${domain}" || true
  local docroot user
  docroot="$(hm_ssl_docroot_for_domain "${domain}" 2>/dev/null || true)"
  user="$(hm_ssl_user_for_domain "${domain}" 2>/dev/null || true)"
  hm_info "HTTP challenge…"
  hm_ssl_precheck_http "${domain}" "${docroot}" "${user}" || true
  echo

  local logf snippet cause
  local found_log=0
  while IFS= read -r logf; do
    [[ -n "${logf}" && -f "${logf}" ]] || continue
    found_log=1
    snippet="$(tail -n 80 "${logf}" 2>/dev/null | grep -iE 'error|fail|nxdomain|rate.?limit|timeout|unauthorized|invalid|caa|404' | tail -n 15 || true)"
    if [[ -n "${snippet}" ]]; then
      echo "  Log: ${logf}"
      printf '%s\n' "${snippet}" | sed 's/^/    /'
      cause="$(hm_ssl_parse_acme_error "${snippet}")"
      hm_warn "Przyczyna (heurystyka): ${cause}"
      echo
    fi
  done < <(hm_ssl_acme_log_paths "${domain}")

  if [[ "${found_log}" -eq 0 ]]; then
    hm_info "Brak logów acme.sh / letsencrypt dla ${domain}."
  fi
  return 0
}
