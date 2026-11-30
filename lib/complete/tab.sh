#!/usr/bin/env bash
# Complete: bind -x Tab handler + setup readline

# Wywoływane przez: bind -x '"\t": hm_tab_complete'
# WAŻNE:
# - przy 0/1 wyniku NIE wolno nic pisać na stdout/stderr (prompt znika)
# - funkcja MUSI kończyć się statusem 0: przy set -e bind -x zabija cały hmtools
#   (np. ostatnie `[[ … ]] && …` przy parzystej liczbie kandydatów → exit 1)
hm_tab_complete() {
  # bind -x działa w tym samym shellu co REPL (set -euo pipefail)
  set +e

  local line="${READLINE_LINE-}"
  local point="${READLINE_POINT-0}"
  [[ "${point}" -gt ${#line} ]] && point=${#line}

  local left="${line:0:point}"
  local right="${line:point}"

  # początek aktualnego słowa (bez =~ — bezpieczne dla bind -x)
  local start=${#left}
  local ch
  while [[ ${start} -gt 0 ]]; do
    ch="${left:start-1:1}"
    case "${ch}" in
      [[:space:]]) break ;;
    esac
    start=$((start - 1))
  done
  local prefix="${left:0:start}"
  local partial="${left:start}"

  # pierwsze słowo komendy
  local cmd="" rest_line
  rest_line="${line#"${line%%[![:space:]]*}"}"
  cmd="${rest_line%%[[:space:]]*}"

  local -a matches=()
  local m
  local re_empty='^[[:space:]]*$'
  local re_backup_site='backup[[:space:]]+(site|restore|list)[[:space:]]'
  local re_cron_site='cron[[:space:]]+site[[:space:]]'
  local re_cron_user='cron[[:space:]]+(user|edit)[[:space:]]'
  local re_pm2_site='(pm2|apps)[[:space:]]+site[[:space:]]'
  local re_pm2_action='(pm2|apps)[[:space:]]+(restart|reload|stop|start|delete|del|logs|log)[[:space:]]'
  local re_sup_action='supervisor[[:space:]]+(start|stop|restart|logs|log|tail)[[:space:]]'
  local re_mysql_db='(mysql|dbs|db)[[:space:]]+(dump|dump-local|local-dump|import|cli|console|shell|optimize|optimise)[[:space:]]'
  local re_mysql_dump_flags='(mysql|dbs|db)[[:space:]]+dump[[:space:]]+[^[:space:]]+[[:space:]]'
  local re_sec_scan='(security|sec)[[:space:]]+scan[[:space:]]'
  local re_access_site='access[[:space:]]+(status|stat|info)[[:space:]]'
  local re_access_ssh_site='access[[:space:]]+ssh[[:space:]]+(status|passwd|password)[[:space:]]'
  local re_access_ssh_keys_site='access[[:space:]]+ssh[[:space:]]+keys[[:space:]]+(list|ls|add|remove|rm|del)[[:space:]]'
  local re_access_shell_site='access[[:space:]]+ssh[[:space:]]+shell[[:space:]]+(enable|disable|on|off)[[:space:]]'
  local re_access_ftp_site='access[[:space:]]+ftp[[:space:]]+(list|ls|add|create|passwd|password|delete|del|rm)[[:space:]]'
  local re_ols_dom='(ols|lsws)[[:space:]]+(htaccess|hta|cache|lscache|proxy)[[:space:]]+(check|enable|on|status|show|flush|clear|purge)[[:space:]]'
  local re_redis_flush='redis[[:space:]]+flushdb[[:space:]]'
  local re_redis_kill='redis[[:space:]]+client[[:space:]]+kill[[:space:]]'

  if [[ "${prefix}" =~ $re_empty ]]; then
    while IFS= read -r m; do
      [[ -n "${m}" ]] && matches+=("${m}")
    done < <(hm_complete_commands "${partial}")
  else
    case "${cmd}" in
      help|h|\?)
        while IFS= read -r m; do
          [[ -n "${m}" ]] && matches+=("${m}")
        done < <(hm_complete_commands "${partial}")
        for m in info size logs clean htaccess proxy perms; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      logs|log)
        for m in errors stats top follow live help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      monitor)
        if [[ "${prefix}" =~ monitor[[:space:]]+http[[:space:]] ]]; then
          for m in --keyword --expect --timeout --resolve --json --quiet; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ monitor[[:space:]]+watch[[:space:]] ]]; then
          for m in install status disable help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ monitor[[:space:]]+add[[:space:]] ]]; then
          for m in --keyword --expect --timeout --max-ms --fails --url; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in http add remove list watch help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      stats)
        if [[ "${prefix}" =~ stats[[:space:]]+collect[[:space:]] ]]; then
          for m in install status disable run help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ stats[[:space:]]+top[[:space:]] ]]; then
          for m in --since --metric --json; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ stats[[:space:]]+(day|week|month|at)[[:space:]] ]]; then
          for m in --metric --site --json cpu ram swap load io net disk inodes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in day week month top at collect help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      health|status)
        if [[ "${prefix}" =~ health[[:space:]]+watch[[:space:]] ]]; then
          for m in install status disable help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ health[[:space:]]+--check[[:space:]] ]]; then
          for m in --disk --ssl-days --services --notify --json; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in --ram --cpu --count --live --interval --check watch help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      notify)
        for m in status test setup help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      dns)
        if [[ "${prefix}" =~ dns[[:space:]]+check[[:space:]] ]]; then
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ dns[[:space:]]+list[[:space:]] ]]; then
          for m in --type help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ dns[[:space:]]+add[[:space:]] ]]; then
          if [[ "${partial}" == --* ]]; then
            for m in --ttl --prio --yes help; do
              [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
            done
          else
            for m in A AAAA CNAME MX TXT SRV CAA NS; do
              [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
            done
          fi
        elif [[ "${prefix}" =~ dns[[:space:]]+edit[[:space:]] ]]; then
          for m in --value --ttl --prio --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ dns[[:space:]]+delete[[:space:]] ]]; then
          for m in --force --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in check list add edit delete export expiry drift dnssec help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      mail)
        if [[ "${prefix}" =~ mail[[:space:]]+queue[[:space:]]+delete[[:space:]] ]]; then
          for m in --from --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ mail[[:space:]]+queue[[:space:]] ]]; then
          for m in flush delete --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ mail[[:space:]]+log[[:space:]] ]]; then
          for m in --domain --bounced --follow help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ mail[[:space:]]+dkim[[:space:]] ]]; then
          for m in generate --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ mail[[:space:]]+check[[:space:]] ]]; then
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ mail[[:space:]]+forward[[:space:]] ]]; then
          for m in list add remove --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ mail[[:space:]]+catchall[[:space:]] ]]; then
          for m in set off --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ mail[[:space:]]+delete[[:space:]] ]]; then
          for m in --keep-maildir --purge --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ mail[[:space:]]+blacklist[[:space:]] ]]; then
          for m in help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in queue log check dkim blacklist add passwd delete forward catchall help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      services)
        if [[ "${prefix}" =~ services[[:space:]]+(restart|enable|disable|status)[[:space:]] ]]; then
          for m in lsws lscpd mariadb mysql postfix dovecot pdns pure-ftpd opendkim redis fail2ban cron docker supervisor sshd openvpn; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in restart enable disable status list help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      logs|log)
        if [[ "${prefix}" =~ logs[[:space:]]+system[[:space:]] ]]; then
          for m in mail ftp auth cyberpanel modsec lsws mysql --grep --follow --since --errors; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ logs[[:space:]]+clean[[:space:]] ]]; then
          for m in mail ftp auth cyberpanel modsec lsws mysql; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in system clean errors stats follow help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      security|sec)
        if [[ "${prefix}" =~ $re_sec_scan ]]; then
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+waf[[:space:]]+mode[[:space:]] ]]; then
          for m in on detect off --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+waf[[:space:]]+rules[[:space:]] ]]; then
          for m in owasp comodo help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+waf[[:space:]]+rule-file[[:space:]] ]]; then
          for m in disable enable help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+waf[[:space:]]+log[[:space:]] ]]; then
          for m in --domain --ip help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+waf[[:space:]] ]]; then
          for m in status log mode rules rule-file install help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+malware[[:space:]]+schedule[[:space:]] ]]; then
          for m in weekly daily status disable --all-sites --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+malware[[:space:]] ]]; then
          for m in status install-clamav schedule scan-all help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+audit[[:space:]] ]]; then
          for m in --json --only --fix --yes ssh kernel fs services web php updates help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+events[[:space:]]+watch[[:space:]] ]]; then
          for m in install status disable run; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+events[[:space:]] ]]; then
          for m in watch --since --notify help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+ssh[[:space:]]+set[[:space:]] ]]; then
          for m in port password-auth root-login; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (security|sec)[[:space:]]+ssh[[:space:]] ]]; then
          for m in set confirm help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in status ports ssh events audit fail2ban ban unban scan malware waf help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      malware)
        if [[ "${prefix}" =~ malware[[:space:]]+scan[[:space:]] ]]; then
          for m in --engine --path --quick --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ malware[[:space:]]+quarantine[[:space:]] ]]; then
          for m in --all-found --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in scan report quarantine restore help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      waf)
        if [[ "${prefix}" =~ waf[[:space:]]+whitelist[[:space:]] ]]; then
          for m in list remove --uri --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in whitelist log help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      firewall|fw)
        if [[ "${prefix}" =~ (firewall|fw)[[:space:]]+(allow|deny)[[:space:]] ]]; then
          for m in --from --comment --force --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in status allow deny remove whitelist help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      limits)
        if [[ "${prefix}" =~ limits[[:space:]]+set[[:space:]] ]]; then
          for m in --cpu --mem --io --tasks --disk --inodes --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in status check set clear show table help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      htaccess|hta)
        for m in check enable help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      vhost|vhconf)
        if [[ "${prefix}" =~ vhost[[:space:]]+show[[:space:]] ]]; then
          for m in --section rewrite context extprocessor module; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in show edit rollback help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      rewrite)
        if [[ "${prefix}" =~ rewrite[[:space:]]+preset[[:space:]] ]]; then
          for m in https www non-www spa list remove help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in preset help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      headers)
        if [[ "${prefix}" =~ headers[[:space:]]+preset[[:space:]] ]]; then
          for m in security remove help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in show preset help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      cache)
        if [[ "${prefix}" =~ cache[[:space:]]+settings[[:space:]] ]]; then
          for m in --ttl --exclude help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in status flush settings help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      proxy)
        for m in status set-port help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      clean)
        for m in --lscache help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      disk|df)
        for m in --drive --inodes --home --heavy --count --deep -p help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      use|enter|cd)
        hm_ensure_sites_cached
        while IFS= read -r m; do
          [[ -n "${m}" ]] && matches+=("${m}")
        done < <(hm_complete_filter_sites "${partial}")
        ;;
      report)
        if [[ "${prefix}" =~ report[[:space:]]+schedule ]]; then
          for m in enable disable status; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in weekly schedule; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      openvpn)
        if [[ "${prefix}" =~ openvpn[[:space:]]+client[[:space:]]+(revoke|renew|export|show|ip)[[:space:]] ]] \
          || [[ "${prefix}" =~ openvpn[[:space:]]+kick[[:space:]] ]]; then
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_openvpn_clients "${partial}")
        elif [[ "${prefix}" =~ openvpn[[:space:]]+client ]]; then
          for m in add export list show ip revoke renew; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ openvpn[[:space:]]+config[[:space:]]+set[[:space:]] ]]; then
          for m in port proto dns endpoint subnet ipv6 mode client-to-client max-clients keepalive; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ openvpn[[:space:]]+config ]]; then
          for m in show set; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ openvpn[[:space:]]+crl ]]; then
          for m in update status; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ openvpn[[:space:]]+schedule ]]; then
          for m in install status disable; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ openvpn[[:space:]]+fail2ban ]]; then
          for m in on off status; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ openvpn[[:space:]]+ca ]]; then
          for m in rotate; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in install status who kick log client config route crl check backup restore audit fail2ban ca uninstall schedule server doctor help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      site|site-create|create-site|new-site)
        local re_site_child='--child-of[[:space:]]+'
        local re_site_val='(^|[[:space:]])(--runtime|--php|--node|--dotnet|--python|--webserver|--db|--process)[[:space:]]+$'
        if [[ "${prefix}" =~ $re_site_child ]]; then
          hm_ensure_sites_cached
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_sites "${partial}")
        elif [[ "${cmd}" == "site" && "${prefix}" =~ site[[:space:]]+env ]]; then
          for m in list set unset show help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${cmd}" == "site" && "${prefix}" =~ site[[:space:]]+show ]]; then
          for m in --json help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${cmd}" == "site" && "${prefix}" =~ site[[:space:]]+runtime ]]; then
          for m in php node python dotnet --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${cmd}" == "site" && "${prefix}" =~ site[[:space:]]+doctor ]]; then
          for m in help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${cmd}" == "new-site" || ( "${cmd}" == "site" && "${prefix}" =~ site[[:space:]]+new ) ]]; then
          if [[ "${prefix}" =~ $re_site_val ]]; then
            while IFS= read -r m; do
              [[ -n "${m}" ]] && matches+=("${m}")
            done < <(hm_complete_site_flag_values "${BASH_REMATCH[2]}" "${partial}")
          else
            for m in --runtime --db --pg-version --redis --framework --db-name --node --node-default --pkg --process --start --port --preset --php --php-preset --php-ext --php-sapi --php-skeleton --php-harden --no-composer --webserver --vhost-type --proxy-port --ssl --from --save-profile --resume --rollback --dry-run --json --cron --cron-cmd --worker --workers --logrotate --health-path --open-port --yes; do
              [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
            done
          fi
        elif [[ "${cmd}" == "site" && ! "${prefix}" =~ site[[:space:]]+(create|new|env|show|manifest|runtime|doctor) ]]; then
          for m in create new env manifest show runtime doctor help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in --php --owner --package --email --child-of --path --ssl --dkim --no-open-basedir --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      alias)
        if [[ "${prefix}" =~ alias[[:space:]]+(add|remove|rm|del|delete)[[:space:]] ]]; then
          for m in --ssl --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in list ls add remove rm help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      child)
        for m in list ls help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      wp)
        if [[ "${prefix}" =~ wp[[:space:]]+update[[:space:]] ]]; then
          for m in core plugins themes all --exclude --no-snapshot --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ wp[[:space:]]+plugin[[:space:]] ]]; then
          for m in activate deactivate list help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ wp[[:space:]]+maintenance[[:space:]] ]]; then
          for m in on off status help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ wp[[:space:]]+search-replace[[:space:]] ]]; then
          for m in --dry-run --execute --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ wp[[:space:]]+install[[:space:]] ]]; then
          for m in --title --admin-email --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in sites install cli-info cli-update plugins plugin update maintenance verify search-replace admin-reset cache cron rollback snaps help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      delete-site|deletesite|destroy-site)
        local re_del_flags='delete-site[[:space:]]+[^[:space:]]+[[:space:]]'
        if [[ "${prefix}" =~ $re_del_flags || "${partial}" == --* ]]; then
          for m in --keep-db --keep-ssl --keep-user; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          hm_ensure_sites_cached
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_sites "${partial}")
        fi
        ;;
      webs|sites|list)
        local re_webs_del='(webs|sites)[[:space:]]+(delete|remove|destroy|rm)[[:space:]]'
        local re_webs_arch='(webs|sites)[[:space:]]+archive[[:space:]]'
        if [[ "${prefix}" =~ $re_webs_del ]]; then
          if [[ "${partial}" == --* ]]; then
            for m in --keep-db --keep-ssl --keep-user; do
              [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
            done
          else
            hm_ensure_sites_cached
            while IFS= read -r m; do
              [[ -n "${m}" ]] && matches+=("${m}")
            done < <(hm_complete_filter_sites "${partial}")
          fi
        elif [[ "${prefix}" =~ $re_webs_arch ]]; then
          hm_ensure_sites_cached
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_sites "${partial}")
        else
          for m in delete remove destroy rm archive --quick -q --suspended; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      suspend)
        for m in --reason --page --allow-ip help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        if [[ "${prefix}" =~ --page[[:space:]] ]]; then
          for m in maintenance 503; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      unsuspend)
        for m in help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      openbasedir)
        for m in status on off help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      archive-site)
        hm_ensure_sites_cached
        while IFS= read -r m; do
          [[ -n "${m}" ]] && matches+=("${m}")
        done < <(hm_complete_filter_sites "${partial}")
        ;;
      backup)
        local re_backup_arch='backup[[:space:]]+archive[[:space:]]'
        if [[ "${prefix}" =~ $re_backup_arch ]]; then
          hm_ensure_sites_cached
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_sites "${partial}")
        elif [[ "${prefix}" =~ $re_backup_site ]]; then
          hm_ensure_sites_cached
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_sites "${partial}")
          if [[ "${prefix}" == *list* && "full" == "${partial}"* ]]; then
            matches+=("full")
          fi
        else
          for m in setup config path root show status targets target full site local inc archive list restore verify prune schedule test help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        if [[ "${prefix}" =~ backup[[:space:]]+target[[:space:]] ]]; then
          for m in add help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ backup[[:space:]]+verify[[:space:]] ]]; then
          for m in schedule enable disable status --json --weekly --target --targets --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ backup[[:space:]]+inc[[:space:]] ]]; then
          for m in init site list restore forget help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ backup[[:space:]]+(site|full|local|inc)[[:space:]] ]]; then
          for m in --target --targets --keep --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      ols|lsws)
        local re_ols_sub='(ols|lsws)[[:space:]]+(htaccess|hta|cache|lscache|proxy|admin|webadmin|vhost|vhconf)[[:space:]]'
        if [[ "${prefix}" =~ $re_ols_dom ]]; then
          # ols cache flush <domena|all>
          hm_complete_push_sites "${partial}"
          if [[ "${prefix}" =~ cache|lscache ]]; then
            [[ -z "${partial}" || "all" == "${partial}"* ]] && matches+=("all")
          fi
        elif [[ "${prefix}" =~ $re_ols_sub ]]; then
          case "${BASH_REMATCH[2]}" in
            htaccess|hta)
              for m in check enable help; do
                [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
              done
              # ols htaccess <domena> (bez check/enable)
              hm_complete_push_sites "${partial}"
              ;;
            cache|lscache)
              for m in status flush settings all help; do
                [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
              done
              hm_complete_push_sites "${partial}"
              ;;
            proxy)
              for m in status set-port help; do
                [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
              done
              hm_complete_push_sites "${partial}"
              ;;
            admin|webadmin)
              for m in status pass help; do
                [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
              done
              ;;
            vhost|vhconf)
              for m in show edit rollback help; do
                [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
              done
              ;;
          esac
        else
          for m in status reload restart log logs error stats top htaccess cache proxy admin vhost help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      ssl)
        local re_ssl_dns='ssl[[:space:]]+issue[[:space:]].*--dns[[:space:]]+$'
        local re_ssl_dom='ssl[[:space:]]+(renew|renewal|issue|mail|diagnose|diag)[[:space:]]'
        if [[ "${prefix}" =~ $re_ssl_dns ]]; then
          for m in pdns cloudflare; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ ssl[[:space:]]+issue[[:space:]] ]]; then
          if [[ "${partial}" == --* ]]; then
            for m in --with-www --aliases --wildcard --dns; do
              [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
            done
          else
            hm_ensure_sites_cached
            while IFS= read -r m; do
              [[ -n "${m}" ]] && matches+=("${m}")
            done < <(hm_complete_filter_sites "${partial}")
          fi
        elif [[ "${prefix}" =~ $re_ssl_dom ]]; then
          hm_ensure_sites_cached
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_sites "${partial}")
        else
          for m in issue renew renewal hostname mail acme-update diagnose help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      renew-ssl|ssl-renew)
        hm_ensure_sites_cached
        while IFS= read -r m; do
          [[ -n "${m}" ]] && matches+=("${m}")
        done < <(hm_complete_filter_sites "${partial}")
        ;;
      mysql|dbs|db)
        local re_mysql_heavy='(mysql|dbs|db)[[:space:]]+heavy[[:space:]]'
        if [[ "${prefix}" =~ $re_mysql_dump_flags ]]; then
          for m in --local help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_mysql_db ]]; then
          if [[ "${partial}" == --* ]]; then
            for m in --local help; do
              [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
            done
          else
            while IFS= read -r m; do
              [[ -n "${m}" ]] && matches+=("${m}")
            done < <(hm_complete_filter_mysql_dbs "${partial}")
          fi
        elif [[ "${prefix}" =~ $re_mysql_heavy ]]; then
          for m in --min-size help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in list ls heavy dump dump-local import cli top processlist optimize create help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      perms|perm)
        for m in check fix help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      cron|crons)
        if [[ "${prefix}" =~ $re_cron_site ]]; then
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ $re_cron_user ]]; then
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_cron_users "${partial}")
          # edit może dostać też domenę zamiast usera
          hm_complete_push_sites "${partial}"
        else
          for m in list ls all global system users site user edit monitor help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      node)
        if [[ "${prefix}" =~ node[[:space:]]+update[[:space:]]+(nvm|npm)[[:space:]] ]]; then
          for m in --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ node[[:space:]]+update[[:space:]] ]]; then
          for m in nvm npm --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in sites list update help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      pm2|apps)
        if [[ "${prefix}" =~ $re_pm2_site ]]; then
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ $re_pm2_action ]]; then
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_pm2 "${partial}")
        else
          for m in list ls status all proxy site ports raw restart reload stop start logs save help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      php)
        local re_php_ver='php[[:space:]]+(update|upgrade|set)[[:space:]]'
        local re_php_ext_inst='php[[:space:]]+ext[[:space:]]+install[[:space:]]'
        local re_php_ext='php[[:space:]]+ext[[:space:]]'
        local re_php_ini_set='php[[:space:]]+ini[[:space:]]+set[[:space:]]'
        local re_php_ini='php[[:space:]]+ini[[:space:]]'
        if [[ "${prefix}" =~ $re_php_ver ]]; then
          local root="${OLS_ROOT:-/usr/local/lsws}" d base bn br oldnull
          oldnull="$(shopt -p nullglob || true)"
          shopt -s nullglob
          for d in "${root}"/lsphp*; do
            [[ -d "${d}" ]] || continue
            base="$(basename "${d}")"
            bn="${base#lsphp}"
            if [[ "${bn}" =~ ^[0-9][0-9]$ ]]; then
              br="${bn:0:1}.${bn:1:1}"
              [[ "${br}" == "${partial}"* || "${bn}" == "${partial}"* ]] && matches+=("${br}")
            fi
          done
          eval "${oldnull}" 2>/dev/null || shopt -u nullglob
        elif [[ "${prefix}" =~ $re_php_ext_inst ]]; then
          for m in imagick redis memcached intl zip soap gd mbstring bcmath opcache apcu; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_php_ext ]]; then
          for m in list ls install modules help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_php_ini_set ]]; then
          for m in memory_limit upload_max_filesize post_max_size max_execution_time max_input_vars opcache.enable; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_php_ini ]]; then
          for m in set show help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in update upgrade set ext ini restart ps help --refresh -r check-update --phpnet; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      integrity)
        if [[ "${prefix}" =~ integrity[[:space:]]+baseline ]]; then
          for m in create update; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ integrity[[:space:]]+schedule ]]; then
          for m in enable disable status; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ integrity[[:space:]]+check ]]; then
          for m in --json --since --notify; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in wp baseline check schedule --all --json help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      vuln)
        for m in os wp eol summary --json --all help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      update)
        if [[ "${prefix}" =~ update[[:space:]]+auto-security[[:space:]] ]]; then
          for m in on off; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ update[[:space:]]+(packages|security|ols|cyberpanel)[[:space:]] ]]; then
          for m in --yes --exclude; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in check security packages ols cyberpanel auto-security help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      update-php|php-update)
        local root="${OLS_ROOT:-/usr/local/lsws}" d base bn br oldnull
        oldnull="$(shopt -p nullglob || true)"
        shopt -s nullglob
        for d in "${root}"/lsphp*; do
          [[ -d "${d}" ]] || continue
          base="$(basename "${d}")"
          bn="${base#lsphp}"
          if [[ "${bn}" =~ ^[0-9][0-9]$ ]]; then
            br="${bn:0:1}.${bn:1:1}"
            [[ "${br}" == "${partial}"* || "${bn}" == "${partial}"* || "${base}" == "${partial}"* ]] && matches+=("${br}")
          fi
        done
        eval "${oldnull}" 2>/dev/null || shopt -u nullglob
        ;;
      redis)
        local re_redis_cfg='redis[[:space:]]+config[[:space:]]'
        local re_redis_client='redis[[:space:]]+client[[:space:]]'
        if [[ "${prefix}" =~ $re_redis_flush ]]; then
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_redis_dbs "${partial}")
        elif [[ "${prefix}" =~ $re_redis_kill ]]; then
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_redis_clients "${partial}")
        elif [[ "${prefix}" =~ $re_redis_cfg ]]; then
          for m in get set help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_redis_client ]]; then
          for m in kill help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in status detect info memory dbs keyspace clients slowlog monitor sites who config flushdb flushall restart client help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      access)
        local re_access_ssh_keys='access[[:space:]]+ssh[[:space:]]+keys[[:space:]]'
        local re_access_ssh='access[[:space:]]+ssh[[:space:]]'
        local re_access_ftp='access[[:space:]]+ftp[[:space:]]'
        local re_access_shell='access[[:space:]]+ssh[[:space:]]+shell[[:space:]]'
        if [[ "${prefix}" =~ $re_access_site \
           || "${prefix}" =~ $re_access_ssh_site \
           || "${prefix}" =~ $re_access_ssh_keys_site \
           || "${prefix}" =~ $re_access_shell_site \
           || "${prefix}" =~ $re_access_ftp_site ]]; then
          hm_complete_push_sites "${partial}"
        elif [[ "${prefix}" =~ $re_access_ssh_keys ]]; then
          for m in list ls add remove rm del help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_access_shell ]]; then
          for m in enable disable on off help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_access_ssh ]]; then
          for m in status passwd password shell keys help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ $re_access_ftp ]]; then
          for m in list ls add create passwd password delete del rm help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in status ssh ftp help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      chrome|chromium|headless)
        if [[ "${prefix}" =~ (chrome|chromium|headless)[[:space:]]+tab[[:space:]] ]]; then
          for m in close activate help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (chrome|chromium|headless)[[:space:]]+clean[[:space:]] ]]; then
          for m in --execute --dry-run --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (chrome|chromium|headless)[[:space:]]+tabs[[:space:]] ]]; then
          for m in --all --pages; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ (chrome|chromium|headless)[[:space:]]+(open|restart)[[:space:]] ]]; then
          for m in --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in info status which version cdp test tabs open tab clean disk ps restart log help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      supervisor)
        if [[ "${prefix}" =~ $re_sup_action ]]; then
          while IFS= read -r m; do
            [[ -n "${m}" ]] && matches+=("${m}")
          done < <(hm_complete_filter_supervisor "${partial}")
        else
          for m in status all info start stop restart reread update logs ctl help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      config)
        for m in track log diff rollback help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      metrics)
        for m in export timer --textfile --yes help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      dashboard)
        for m in build serve schedule publish --port --python --dry-run --yes help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      cf|cloudflare)
        for m in setup realip purge dns attack block status help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        ;;
      docker)
        if [[ "${prefix}" =~ docker[[:space:]]+compose[[:space:]] ]]; then
          for m in ls list pull up; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ docker[[:space:]]+(prune|clean)[[:space:]] ]] \
          || [[ "${prefix}" =~ docker[[:space:]]+system[[:space:]]+prune[[:space:]] ]]; then
          for m in --all -a --images --volumes --dry-run --execute --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ docker[[:space:]]+(df|disk)[[:space:]] ]] \
          || [[ "${prefix}" =~ docker[[:space:]]+system[[:space:]]+df[[:space:]] ]]; then
          for m in --verbose -v; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ docker[[:space:]]+system[[:space:]] ]]; then
          for m in df prune; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ docker[[:space:]]+(logs|restart|stop|start)[[:space:]] ]]; then
          :
        else
          for m in status all logs restart stop start compose df prune system help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      git)
        if [[ "${prefix}" =~ git[[:space:]]+attach[[:space:]] ]]; then
          for m in --branch --path --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ git[[:space:]]+key[[:space:]] ]]; then
          for m in --force help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in status key attach path help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
      deploy)
        if [[ "${prefix}" =~ deploy[[:space:]]+rollback[[:space:]] ]]; then
          for m in --yes; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        elif [[ "${prefix}" =~ deploy[[:space:]]+config[[:space:]] ]]; then
          for m in --init help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        else
          for m in rollback config log --branch --no-build --force --files --db --exclude --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
          hm_complete_push_sites "${partial}"
        fi
        ;;
      clone)
        for m in --db-only --files-only --no-index --basic-auth --yes help; do
          [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
        done
        hm_complete_push_sites "${partial}"
        ;;
      staging)
        if [[ "${prefix}" =~ staging[[:space:]]+deploy[[:space:]] ]]; then
          for m in --files --db --exclude --yes help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
          hm_complete_push_sites "${partial}"
        else
          for m in deploy list help; do
            [[ "${m}" == "${partial}"* ]] && matches+=("${m}")
          done
        fi
        ;;
    esac
  fi

  local n="${#matches[@]}"
  if [[ "${n}" -eq 0 ]]; then
    set -e
    return 0
  fi

  if [[ "${n}" -eq 1 ]]; then
    READLINE_LINE="${prefix}${matches[0]}${right}"
    READLINE_POINT=$(( ${#prefix} + ${#matches[0]} ))
    set -e
    return 0
  fi

  # wiele trafień: najpierw tylko wspólny prefix (BEZ listy = prompt zostaje)
  local common
  common="$(printf '%s\n' "${matches[@]}" | hm_complete_common_prefix)"
  if [[ -n "${common}" && "${#common}" -gt ${#partial} ]]; then
    READLINE_LINE="${prefix}${common}${right}"
    READLINE_POINT=$(( ${#prefix} + ${#common} ))
    set -e
    return 0
  fi

  # drugi Tab przy tym samym partial — pokaż kandydatów; readline (-p) odtworzy prompt
  printf '\n'
  local col=0
  for m in "${matches[@]}"; do
    printf '  %-36s' "${m}"
    col=$((col + 1))
    if [[ $((col % 2)) -eq 0 ]]; then
      printf '\n'
    fi
  done
  if [[ $((col % 2)) -ne 0 ]]; then
    printf '\n'
  fi

  set -e
  return 0
}

hm_setup_readline_complete() {
  [[ -t 0 ]] || return 0
  bind -x '"\t": hm_tab_complete' 2>/dev/null || true
  bind 'set completion-ignore-case on' 2>/dev/null || true
  bind 'set show-all-if-ambiguous on' 2>/dev/null || true
  bind 'set skip-completed-text on' 2>/dev/null || true
  # horizontals scroll czasem zostawia „ucięty” prompt po bind -x
  bind 'set horizontal-scroll-mode off' 2>/dev/null || true
}
