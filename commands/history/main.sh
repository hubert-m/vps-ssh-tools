#!/usr/bin/env bash
# Moduł: history — ostatnie polecenia hmtools (jak history w bashu)


_hm_cmd_help history <<'EOF'
Użycie:
  history              ostatnie polecenia (domyślnie 50, numer jak w bashu)
  history N            ostatnie N poleceń (N ≥ 0)
  history -c           wyczyść historię
  history -d N         usuń wpis o numerze N

Lista jest numerowana od najstarszego zapisanego polecenia; na dole jest najnowsze.
Domyślny limit zmienia HISTORY_LIMIT w hmtools.conf (plik: /var/lib/hmtools/history).
EOF

hm_history_file() {
  printf '%s' "${HISTORY_FILE:-/var/lib/hmtools/history}"
}

hm_history_limit() {
  local n="${HISTORY_LIMIT:-50}"
  [[ "${n}" =~ ^[0-9]+$ ]] || n=50
  printf '%s' "${n}"
}

# Dopisz jedną linię tak, jak użytkownik ją wpisał. Błąd zapisu nie przerywa polecenia.
hm_history_append() {
  local line="${*:-}" f dir max n tmp
  line="${line#"${line%%[![:space:]]*}"}"
  line="${line%"${line##*[![:space:]]}"}"
  [[ -n "${line}" ]] || return 0
  f="$(hm_history_file)"
  [[ -n "${f}" && ! -L "${f}" ]] || return 0
  if [[ -e "${f}" && ! -f "${f}" ]]; then
    return 0
  fi
  dir="$(dirname "${f}")"
  mkdir -m 0700 -p "${dir}" 2>/dev/null || mkdir -p "${dir}" 2>/dev/null || return 0
  printf '%s\n' "${line}" >> "${f}" || return 0
  chmod 600 "${f}" 2>/dev/null || true
  max="${HISTORY_FILE_MAX:-2000}"
  [[ "${max}" =~ ^[0-9]+$ ]] || max=2000
  [[ "${max}" -eq 0 ]] && return 0
  n="$(wc -l < "${f}" 2>/dev/null | tr -d '[:space:]')"
  [[ "${n}" =~ ^[0-9]+$ && "${n}" -gt "${max}" ]] || return 0
  tmp="$(mktemp "${TMP_DIR:-/tmp}/hmtools-hist.XXXXXX" 2>/dev/null || mktemp)"
  if tail -n "${max}" "${f}" > "${tmp}"; then
    cat "${tmp}" > "${f}" || true
    chmod 600 "${f}" 2>/dev/null || true
  fi
  rm -f "${tmp}"
  return 0
}

hm_history_show() {
  local want="${1:-50}" f total start width
  [[ "${want}" =~ ^[0-9]+$ ]] || want=50
  f="$(hm_history_file)"
  if [[ ! -f "${f}" ]]; then
    hm_info "Brak poleceń w historii."
    return 0
  fi
  total="$(wc -l < "${f}" 2>/dev/null | tr -d '[:space:]')"
  [[ "${total}" =~ ^[0-9]+$ ]] || total=0
  if [[ "${total}" -eq 0 || "${want}" -eq 0 ]]; then
    [[ "${total}" -eq 0 ]] && hm_info "Brak poleceń w historii."
    return 0
  fi
  [[ "${want}" -gt "${total}" ]] && want="${total}"
  start="$((total - want + 1))"
  width="${#total}"
  [[ "${width}" -lt 5 ]] && width=5
  tail -n "${want}" "${f}" | awk -v start="${start}" -v w="${width}" '{
    printf "%*d  %s\n", w, start + NR - 1, $0
  }'
}

hm_history_clear() {
  local f
  f="$(hm_history_file)"
  [[ -L "${f}" ]] && { hm_err "Historia jest dowiązaniem — nie czyszczę ${f}."; return 1; }
  mkdir -m 0700 -p "$(dirname "${f}")" 2>/dev/null || true
  : > "${f}" || { hm_err "Nie udało się wyczyścić historii."; return 1; }
  chmod 600 "${f}" 2>/dev/null || true
  hm_ok "Historia wyczyszczona."
}

hm_history_delete() {
  local n="${1:-}" f total tmp
  [[ "${n}" =~ ^[1-9][0-9]*$ ]] || { hm_err "Użycie: history -d <numer>"; return 1; }
  f="$(hm_history_file)"
  [[ -f "${f}" && ! -L "${f}" ]] || { hm_err "Pozycja poza zakresem: ${n}"; return 1; }
  total="$(wc -l < "${f}" 2>/dev/null | tr -d '[:space:]')"
  [[ "${total}" =~ ^[0-9]+$ ]] || total=0
  if [[ "${n}" -gt "${total}" ]]; then
    hm_err "Pozycja poza zakresem: ${n}"
    return 1
  fi
  tmp="$(mktemp "${TMP_DIR:-/tmp}/hmtools-hist.XXXXXX" 2>/dev/null || mktemp)"
  awk -v n="${n}" 'NR != n { print }' "${f}" > "${tmp}" || { rm -f "${tmp}"; return 1; }
  cat "${tmp}" > "${f}" || { rm -f "${tmp}"; return 1; }
  rm -f "${tmp}"
  chmod 600 "${f}" 2>/dev/null || true
  return 0
}

cmd_history() {
  local arg="${1:-}"
  case "${arg}" in
    help|-h|--help)
      hm_help_topic history
      return 0
      ;;
    -c)
      [[ -z "${2:-}" ]] || { hm_err "Użycie: history -c"; return 1; }
      hm_history_clear
      return $?
      ;;
    -d)
      [[ -n "${2:-}" && -z "${3:-}" ]] || { hm_err "Użycie: history -d <numer>"; return 1; }
      hm_history_delete "${2}"
      return $?
      ;;
    "")
      hm_history_show "$(hm_history_limit)"
      return 0
      ;;
    *)
      [[ -z "${2:-}" && "${arg}" =~ ^[0-9]+$ ]] || {
        hm_err "Użycie: history [N] | history -c | history -d N"
        return 1
      }
      hm_history_show "${arg}"
      return 0
      ;;
  esac
}

_hm_cmd_register history cmd_history 0
