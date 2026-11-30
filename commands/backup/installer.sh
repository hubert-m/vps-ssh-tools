#!/usr/bin/env bash
# backup site --make-installer → install.sh w katalogu snapshotu

# Z argv zdejmij --make-installer. Reszta ląduje w HM_BACKUP_ARGS_REST.
# Ustawia HM_BACKUP_MAKE_INSTALLER=0|1.
hm_backup_take_installer_flag() {
  HM_BACKUP_MAKE_INSTALLER=0
  local -a rest=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --make-installer)
        HM_BACKUP_MAKE_INSTALLER=1
        shift
        ;;
      -*)
        hm_err "Nieznana flaga: $1 (dozwolone: --make-installer, --target, --targets)"
        return 1
        ;;
      *)
        rest+=("$1")
        shift
        ;;
    esac
  done
  HM_BACKUP_ARGS_REST=()
  if [[ ${#rest[@]} -gt 0 ]]; then
    HM_BACKUP_ARGS_REST=("${rest[@]}")
  fi
  export HM_BACKUP_MAKE_INSTALLER
}

_hm_backup_sh_sq() {
  local s="${1:-}"
  s="${s//\'/\'\\\'\'}"
  printf "'%s'" "${s}"
}

# Szablon instalatora (bez rozwijania — dane są nad nim).
hm_backup_installer_template() {
  cat <<'HM_INSTALLER_TEMPLATE'

# --- poniżej logika instalatora (nie edytuj ręcznie danych powyżej) ---

say() { printf '%s\n' "$*"; }
die() { printf 'Błąd: %s\n' "$*" >&2; exit 1; }

REPLY_VAL=""
ask() {
  local prompt="$1" default="${2:-}" ans=""
  if [[ -n "${default}" ]]; then
    read -r -p "${prompt} [${default}]: " ans || die "przerwano odczyt"
    REPLY_VAL="${ans:-${default}}"
  else
    read -r -p "${prompt}: " ans || die "przerwano odczyt"
    REPLY_VAL="${ans}"
  fi
}

ask_yes() {
  local prompt="$1" ans=""
  read -r -p "${prompt} [yes/N]: " ans || die "przerwano odczyt"
  case "${ans}" in
    yes|YES|y|Y|tak|Tak) return 0 ;;
    *) return 1 ;;
  esac
}

valid_unix() { [[ "${1:-}" =~ ^[a-zA-Z_][a-zA-Z0-9_-]{0,31}$ ]]; }
valid_ident() { [[ "${1:-}" =~ ^[a-zA-Z0-9_-]{1,64}$ ]]; }

valid_abs_path() {
  local p="${1:-}" rest part
  [[ "${p}" == /* ]] || return 1
  [[ "${p}" != *$'\n'* && "${p}" != *$'\r'* ]] || return 1
  rest="${p#/}"
  [[ -n "${rest}" ]] || return 1
  while [[ -n "${rest}" ]]; do
    part="${rest%%/*}"
    [[ -z "${part}" || "${part}" == "." || "${part}" == ".." ]] && return 1
    if [[ "${rest}" == */* ]]; then
      rest="${rest#*/}"
    else
      rest=""
    fi
  done
  return 0
}

sql_lit() {
  local s="${1:-}"
  s="${s//\'/\'\'}"
  printf "'%s'" "${s}"
}

mysql_bin() {
  if command -v mysql >/dev/null 2>&1; then
    printf '%s\n' mysql
  elif command -v mariadb >/dev/null 2>&1; then
    printf '%s\n' mariadb
  else
    return 1
  fi
}

PASSPHRASE=""
decrypt_to() {
  local src="$1" dest="$2"
  command -v openssl >/dev/null 2>&1 || die "potrzebny openssl do odszyfrowania ${src}"
  if [[ -z "${PASSPHRASE}" ]]; then
    read -r -s -p "Hasło szyfrowania kopii (openssl AES-256-CBC): " PASSPHRASE || die "przerwano odczyt"
    printf '\n'
    [[ -n "${PASSPHRASE}" ]] || die "puste hasło"
  fi
  BACKUP_ENCRYPT_PASSPHRASE="${PASSPHRASE}" openssl enc -d -aes-256-cbc -pbkdf2 -salt \
    -pass env:BACKUP_ENCRYPT_PASSPHRASE -in "${src}" -out "${dest}" \
    || die "odszyfrowanie nieudane: ${src}"
}

cd "$(dirname "$0")" || die "nie mogę wejść do katalogu install.sh"
SNAP="$(pwd)"

say ""
say "Instalator kopii hmtools"
say "  Domena (z kopii) : ${DOMAIN:-?}"
say "  Stamp           : ${STAMP:-?}"
say "  Host źródłowy   : ${SRC_HOST:-?}"
say "  Katalog w kopii : ${SITE_ROOT:-?}"
say "  Docroot w kopii : ${DOCROOT:-?}"
say "  User SSH w kopii: ${SITE_USER:-nie wykryto}"
[[ -n "${SITE_HOME:-}" ]] && say "  Home w kopii    : ${SITE_HOME}"
[[ -n "${PHP_VER:-}" ]] && say "  PHP w kopii     : ${PHP_VER} (informacja — instalator nie zmienia wersji PHP)"
say "  Snapshot        : ${SNAP}"
say ""
say "Skrypt pyta o katalog, konto SSH i bazy. Nie konfiguruje vhosta ani PHP."
say "Na końcu pokaże plan i czeka na yes."
say ""

[[ "$(id -u)" -eq 0 ]] || die "uruchom jako root (useradd i import MySQL)"

# --- katalog ---
DEST=""
while true; do
  ask "Katalog, do którego wypakować pliki serwisu" "${SITE_ROOT}"
  DEST="${REPLY_VAL}"
  valid_abs_path "${DEST}" || { say "Podaj absolutną ścieżkę bez '..'."; continue; }
  break
done

# --- konto Unix ---
UNIX_MODE=""
UNIX_LOGIN=""
UNIX_HOME=""
say ""
say "Konto SSH / Unix"
if [[ -n "${SITE_USER}" ]]; then
  say "  Wykryto w kopii: ${SITE_USER}${SITE_HOME:+ (home ${SITE_HOME})}"
else
  say "  W kopii nie ma nazwy konta SSH."
fi
say "  1) Utwórz konto jak w kopii (jeśli login już jest — użyj istniejącego, bez zmiany hasła)"
say "  2) Użyj innego istniejącego konta"
say "  3) Nie ustawiaj właściciela (pliki zostaną jako root)"
while true; do
  local_def="1"
  [[ -z "${SITE_USER}" ]] && local_def="3"
  ask "Wybór" "${local_def}"
  case "${REPLY_VAL}" in
    1)
      ask "Login nowego lub istniejącego konta" "${SITE_USER}"
      UNIX_LOGIN="${REPLY_VAL}"
      valid_unix "${UNIX_LOGIN}" || { say "Niedozwolony login."; continue; }
      if id "${UNIX_LOGIN}" >/dev/null 2>&1; then
        UNIX_MODE="use"
        UNIX_HOME="$(getent passwd "${UNIX_LOGIN}" | awk -F: '{print $6}')"
        say "Konto ${UNIX_LOGIN} już jest. Home: ${UNIX_HOME:-?}. Hasła nie zmieniam."
      else
        UNIX_MODE="create"
        ask "Home nowego konta" "${DEST}"
        UNIX_HOME="${REPLY_VAL}"
        valid_abs_path "${UNIX_HOME}" || { say "Home musi być absolutną ścieżką."; continue; }
      fi
      break
      ;;
    2)
      ask "Login istniejącego konta" ""
      UNIX_LOGIN="${REPLY_VAL}"
      valid_unix "${UNIX_LOGIN}" || { say "Niedozwolony login."; continue; }
      if ! id "${UNIX_LOGIN}" >/dev/null 2>&1; then
        say "Nie ma konta ${UNIX_LOGIN}."
        continue
      fi
      UNIX_MODE="use"
      UNIX_HOME="$(getent passwd "${UNIX_LOGIN}" | awk -F: '{print $6}')"
      say "Użyję ${UNIX_LOGIN}, home ${UNIX_HOME:-?}."
      break
      ;;
    3)
      UNIX_MODE="skip"
      say "Właściciel plików: root."
      break
      ;;
    *) say "Wpisz 1, 2 albo 3." ;;
  esac
done

# --- bazy ---
declare -a PLAN_DB_NAME=() PLAN_DB_DUMP=() PLAN_DB_USER=() PLAN_DB_USER_MODE=() PLAN_DB_PASS=()
idx=0
row_n="${#DB_ROWS[@]}"
ri=0
while [[ "${ri}" -lt "${row_n}" ]]; do
  row="${DB_ROWS[ri]}"
  ri=$((ri + 1))
  orig="${row%%|*}"
  proposed="${row#*|}"
  [[ "${proposed}" == "${row}" ]] && proposed=""
  [[ "${proposed}" == "-" ]] && proposed=""
  say ""
  say "Baza z kopii: ${orig}"
  [[ -n "${proposed}" ]] && say "  Wykryty user MySQL: ${proposed}" || say "  User MySQL: nie wykryto"
  ask "Importować bazę ${orig}? (tak/nie)" "tak"
  case "${REPLY_VAL}" in
    tak|Tak|t|T|yes|y|Y) ;;
    *) say "Pomijam ${orig}."; continue ;;
  esac
  dump=""
  if [[ -f "${SNAP}/db/${orig}.sql.gz" ]]; then
    dump="${SNAP}/db/${orig}.sql.gz"
  elif [[ -f "${SNAP}/db/${orig}.sql.gz.enc" ]]; then
    dump="${SNAP}/db/${orig}.sql.gz.enc"
  else
    say "Brak pliku db/${orig}.sql.gz — pomijam."
    continue
  fi
  while true; do
    ask "Nazwa bazy na tym serwerze" "${orig}"
    dbname="${REPLY_VAL}"
    valid_ident "${dbname}" || { say "Niedozwolona nazwa bazy."; continue; }
    break
  done
  say "  1) Utwórz nowego usera MySQL i nadaj mu prawa do tej bazy"
  say "  2) Użyj istniejącego usera MySQL (tylko GRANT, hasła nie zmieniam)"
  say "  3) Pomiń konto (sam import)"
  udef="1"
  [[ -z "${proposed}" ]] && udef="3"
  while true; do
    ask "Wybór konta MySQL" "${udef}"
    case "${REPLY_VAL}" in
      1)
        ask "Login nowego usera MySQL" "${proposed}"
        dbuser="${REPLY_VAL}"
        valid_ident "${dbuser}" || { say "Niedozwolony login MySQL."; continue; }
        read -r -s -p "Hasło (Enter = wygeneruj): " dbpass || die "przerwano odczyt"
        printf '\n'
        if [[ -z "${dbpass}" ]]; then
          if command -v openssl >/dev/null 2>&1; then
            dbpass="$(openssl rand -base64 24)"
            dbpass="${dbpass//[^A-Za-z0-9]/}"
            dbpass="${dbpass:0:20}"
          else
            dbpass="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
          fi
          [[ -n "${dbpass}" ]] || die "nie udało się wygenerować hasła"
          say "Wygenerowane hasło dla ${dbuser} zostanie pokazane w podsumowaniu po instalacji."
        fi
        umode="create"
        break
        ;;
      2)
        ask "Login istniejącego usera MySQL" "${proposed}"
        dbuser="${REPLY_VAL}"
        valid_ident "${dbuser}" || { say "Niedozwolony login MySQL."; continue; }
        umode="grant"
        dbpass=""
        break
        ;;
      3)
        umode="skip"
        dbuser=""
        dbpass=""
        break
        ;;
      *) say "Wpisz 1, 2 albo 3." ;;
    esac
  done
  PLAN_DB_NAME[idx]="${dbname}"
  PLAN_DB_DUMP[idx]="${dump}"
  PLAN_DB_USER[idx]="${dbuser}"
  PLAN_DB_USER_MODE[idx]="${umode}"
  PLAN_DB_PASS[idx]="${dbpass}"
  idx=$((idx + 1))
done

say ""
say "Plan instalacji"
say "  Wypakować pliki do : ${DEST}"
case "${UNIX_MODE}" in
  create) say "  Konto SSH         : utworzyć ${UNIX_LOGIN}, home ${UNIX_HOME}; pliki → ${UNIX_LOGIN}" ;;
  use)    say "  Konto SSH         : istniejące ${UNIX_LOGIN}; pliki → ${UNIX_LOGIN}" ;;
  skip)   say "  Konto SSH         : pominąć (właściciel root)" ;;
esac
if [[ "${idx}" -eq 0 ]]; then
  say "  Bazy              : brak importu"
else
  i=0
  while [[ "${i}" -lt "${idx}" ]]; do
    extra=""
    case "${PLAN_DB_USER_MODE[i]}" in
      create) extra="nowy user ${PLAN_DB_USER[i]}" ;;
      grant)  extra="istniejący user ${PLAN_DB_USER[i]} (GRANT)" ;;
      skip)   extra="bez konta MySQL" ;;
    esac
    say "  Baza              : ${PLAN_DB_DUMP[i]##*/} → ${PLAN_DB_NAME[i]} (${extra})"
    i=$((i + 1))
  done
fi
[[ -f "${SNAP}/vhost.conf" ]] && say "  vhost.conf jest w kopii — nie zostanie podpięty automatycznie."
say ""
ask_yes "Wykonać ten plan? Wpisz yes" || die "anulowano"

# --- wykonanie: pliki ---
workdir="$(mktemp -d /tmp/hmtools-install.XXXXXX)"
trap 'rm -rf "${workdir}"' EXIT
archive=""
if [[ -f "${SNAP}/files.tar.gz" ]]; then
  archive="${SNAP}/files.tar.gz"
elif [[ -f "${SNAP}/files.tar.gz.enc" ]]; then
  archive="${workdir}/files.tar.gz"
  decrypt_to "${SNAP}/files.tar.gz.enc" "${archive}"
elif [[ -d "${SNAP}/files.chunks" ]]; then
  archive="${workdir}/files.tar.gz"
  # shellcheck disable=SC2012
  parts="$(find "${SNAP}/files.chunks" -name 'files.tar.gz.part_*' | sort)"
  [[ -n "${parts}" ]] || die "brak plików files.chunks/files.tar.gz.part_*"
  : > "${archive}"
  while IFS= read -r part; do
    [[ -n "${part}" ]] || continue
    cat "${part}" >> "${archive}"
  done <<< "${parts}"
else
  die "brak files.tar.gz, files.tar.gz.enc ani files.chunks/"
fi
gzip -t "${archive}" || die "archiwum plików nie przechodzi gzip -t"
mkdir -p "${DEST}"
if [[ -n "$(find "${DEST}" -mindepth 1 -print -quit 2>/dev/null)" ]]; then
  say "Katalog ${DEST} nie jest pusty. Pliki z kopii nadpiszą te o tych samych ścieżkach."
  ask_yes "Kontynuować wypakowanie do niepustego katalogu? Wpisz yes" || die "anulowano"
fi
tar -C "${DEST}" --no-same-owner -xzf "${archive}"
say "Pliki wypakowane do ${DEST}."

case "${UNIX_MODE}" in
  create)
    if [[ -d "${UNIX_HOME}" ]]; then
      useradd -d "${UNIX_HOME}" -M -s /bin/bash "${UNIX_LOGIN}"
    else
      useradd -d "${UNIX_HOME}" -m -s /bin/bash "${UNIX_LOGIN}"
    fi
    chown -R "${UNIX_LOGIN}:${UNIX_LOGIN}" "${DEST}"
    say "Utworzono ${UNIX_LOGIN} i ustawiono właściciela ${DEST}."
    ;;
  use)
    chown -R "${UNIX_LOGIN}:${UNIX_LOGIN}" "${DEST}"
    say "Właściciel ${DEST}: ${UNIX_LOGIN}."
    ;;
  skip) ;;
esac

# --- wykonanie: bazy ---
if [[ "${idx}" -gt 0 ]]; then
  mcli="$(mysql_bin)" || die "brak klienta mysql/mariadb"
  i=0
  while [[ "${i}" -lt "${idx}" ]]; do
    dbname="${PLAN_DB_NAME[i]}"
    dump="${PLAN_DB_DUMP[i]}"
    dbuser="${PLAN_DB_USER[i]}"
    umode="${PLAN_DB_USER_MODE[i]}"
    dbpass="${PLAN_DB_PASS[i]}"
    sql="${workdir}/db-${i}.sql.gz"
    if [[ "${dump}" == *.enc ]]; then
      decrypt_to "${dump}" "${sql}"
    else
      sql="${dump}"
    fi
    orig_base="$(basename "${dump}")"
    orig_base="${orig_base%.enc}"
    orig_base="${orig_base%.sql.gz}"
    create_sql="${SNAP}/db/${orig_base}.create.sql"
    if [[ -f "${create_sql}" && "${dbname}" == "${orig_base}" ]]; then
      "${mcli}" < "${create_sql}" || die "CREATE DATABASE z ${create_sql} nieudane"
    else
      "${mcli}" -e "CREATE DATABASE IF NOT EXISTS \`${dbname}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" \
        || die "CREATE DATABASE ${dbname} nieudane"
    fi
    exists="$("${mcli}" -N -e "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME=$(sql_lit "${dbname}");" | tr -d '[:space:]')"
    if [[ "${exists}" != "0" ]]; then
      nonempty="$("${mcli}" -N -e "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=$(sql_lit "${dbname}");" | tr -d '[:space:]')"
      if [[ "${nonempty}" != "0" ]]; then
        say "Baza ${dbname} już ma tabele (${nonempty}). Import dopisze/nadpisze obiekty z dumpa."
        ask_yes "Importować do istniejącej bazy ${dbname}? Wpisz yes" || die "anulowano przy bazie ${dbname}"
      fi
    fi
    gzip -dc "${sql}" | "${mcli}" "${dbname}" || die "import ${dbname} nieudany"
    say "Zaimportowano ${dbname}."
    case "${umode}" in
      create)
        have_user="$("${mcli}" -N -e "SELECT COUNT(*) FROM mysql.user WHERE user=$(sql_lit "${dbuser}") AND host='localhost';" | tr -d '[:space:]')"
        if [[ "${have_user}" == "0" ]]; then
          "${mcli}" -e "CREATE USER $(sql_lit "${dbuser}")@'localhost' IDENTIFIED BY $(sql_lit "${dbpass}");" \
            || die "CREATE USER ${dbuser} nieudane"
          say "Konto MySQL ${dbuser}@localhost — hasło: ${dbpass}"
        else
          say "Konto MySQL ${dbuser}@localhost już jest — hasła nie zmieniam."
        fi
        "${mcli}" -e "GRANT ALL PRIVILEGES ON \`${dbname}\`.* TO $(sql_lit "${dbuser}")@'localhost'; FLUSH PRIVILEGES;" \
          || die "GRANT dla ${dbuser} nieudane"
        ;;
      grant)
        "${mcli}" -e "GRANT ALL PRIVILEGES ON \`${dbname}\`.* TO $(sql_lit "${dbuser}")@'localhost'; FLUSH PRIVILEGES;" \
          || die "GRANT dla ${dbuser} nieudane (czy user istnieje?)"
        say "GRANT na ${dbname} dla ${dbuser}@localhost."
        ;;
      skip) ;;
    esac
    i=$((i + 1))
  done
fi

say ""
say "Gotowe."
say "  Pliki: ${DEST}"
[[ "${UNIX_MODE}" != "skip" ]] && say "  Właściciel: ${UNIX_LOGIN}"
[[ -f "${SNAP}/vhost.conf" ]] && say "  vhost ze starego serwera: ${SNAP}/vhost.conf (niepodpięty)"
[[ -n "${DOCROOT}" && "${DOCROOT}" != "${SITE_ROOT}" ]] && say "  Docroot w oryginale był: ${DOCROOT} (względem katalogu kopii: ${DOCROOT#"${SITE_ROOT}"})."
say "Serwer WWW i PHP ustaw ręcznie pod ten katalog."
HM_INSTALLER_TEMPLATE
}

# hm_backup_render_installer --out plik --domain … --stamp … --root … --docroot …
#   --user … --home … --php … --host … [--db 'nazwa|user']
hm_backup_render_installer() {
  local out="" domain="" stamp="" root="" docroot="" user="" home="" php="" host=""
  local -a dbs=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --out) out="${2:-}"; shift 2 ;;
      --domain) domain="${2:-}"; shift 2 ;;
      --stamp) stamp="${2:-}"; shift 2 ;;
      --root) root="${2:-}"; shift 2 ;;
      --docroot) docroot="${2:-}"; shift 2 ;;
      --user) user="${2:-}"; shift 2 ;;
      --home) home="${2:-}"; shift 2 ;;
      --php) php="${2:-}"; shift 2 ;;
      --host) host="${2:-}"; shift 2 ;;
      --db) dbs+=("${2:-}"); shift 2 ;;
      *)
        hm_err "hm_backup_render_installer: nieznany argument ${1}"
        return 1
        ;;
    esac
  done
  [[ -n "${out}" && -n "${domain}" ]] || {
    hm_err "hm_backup_render_installer: brak --out lub --domain"
    return 1
  }
  {
    printf '%s\n' '#!/usr/bin/env bash'
    printf '%s\n' '# Instalator kopii strony hmtools. W katalogu snapshotu: bash install.sh'
    printf '%s\n' 'set -euo pipefail'
    printf 'DOMAIN=%s\n' "$(_hm_backup_sh_sq "${domain}")"
    printf 'STAMP=%s\n' "$(_hm_backup_sh_sq "${stamp}")"
    printf 'SITE_ROOT=%s\n' "$(_hm_backup_sh_sq "${root}")"
    printf 'DOCROOT=%s\n' "$(_hm_backup_sh_sq "${docroot}")"
    printf 'SITE_USER=%s\n' "$(_hm_backup_sh_sq "${user}")"
    printf 'SITE_HOME=%s\n' "$(_hm_backup_sh_sq "${home}")"
    printf 'PHP_VER=%s\n' "$(_hm_backup_sh_sq "${php}")"
    printf 'SRC_HOST=%s\n' "$(_hm_backup_sh_sq "${host}")"
    printf '%s\n' 'DB_ROWS=('
    local row
    for row in ${dbs[@]+"${dbs[@]}"}; do
      printf '  %s\n' "$(_hm_backup_sh_sq "${row}")"
    done
    printf '%s\n' ')'
    hm_backup_installer_template
  } > "${out}"
  chmod 755 "${out}" 2>/dev/null || true
}
