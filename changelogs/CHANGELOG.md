# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/pl/1.1.0/) · [Semantic Versioning](https://semver.org/lang/pl/).

Pliki punktowe dla CLI (`version`, `update-hmtools`): ten katalog (`changelogs/*.txt`).

**Instalator** (`install.sh` z brancha `develop`) domyślnie instaluje **najnowszy git tag**.  
Konkretną wersję wymuszasz zmienną `HMTOOLS_VERSION`.

```bash
# zawsze najnowszy tag
curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash
```

---

## [Unreleased] / [vX.Y.Z]

## [v1.0.1]

- Fix: backup restore/clone ownership — HOME OLS `user:user` (+ `o+x` gdy 750); `public_html` zostaje `user:nobody` (worker lshttpd, inaczej restrained OLS → HTTP 404); www-data/nginx bez zmian; test-os-web-group
- Fix: webs delete / archive — błąd SQL przy kasowaniu wpisu CyberPanel na terminalu; usuwanie idzie dalej
- Fix: ssl renew/issue — acme.sh bez tekstowego `LOG_LEVEL=INFO`/`DEBUG=False` (env + account.conf); fullchain spoza UTF-8 przepisany na PEM przed issueSSL; test-ssl-issue
- Feat: backup site / backup w kontekście — flaga `--make-installer` dodaje `install.sh` (katalog, konto SSH, bazy; propozycje z kopii); test-backup-installer
- Feat: webs purge-panel — kasuje sam wpis CyberPanel (websiteFunctions_websites) bez katalogu strony; błąd SQL na terminalu, kolejne DELETE idą dalej; test-delete-purge-panel
- Feat: disk --heavy -p ŚCIEŻKA — skan od podanego katalogu zamiast od /; test-disk-heavy
- Feat: history — ostatnie polecenia hmtools (domyślnie 50, history N, -c, -d); test-history
- Fix: ssl renew/issue — błędy acme.sh/openssl na terminalu (bez /dev/null); tekstowy LOG_LEVEL idzie do acme jako 3 (więcej logu), nie jest uciszany

## [v1.0.0]

- Feat: disk w kontekście [domena]> — raport i `--heavy` tylko w HOME serwisu (nie cały `/` / `/home`)
- Fix: test-memory — `HM_MEM_VIRT=none` (hermetycznie; bez `systemd-detect-virt` w kontenerze)
- Fix: test-site-wizard-secrets — `lib-test-site.sh` + mocki Node (index/nvm); `site-new-rc` PASS
- Fix: test-site-wizard-fixtures — snap `nginx-proxy` z domyślnym aliasem `www.app.example`
- Fix: backup prune — `partial` z payloadem pod keep_min; błąd odczytu manifestu ⇒ pomiń domenę; `type=archive` bez auto-purge; test-backup-prune-safety
- Fix: archive — weryfikacja SHA256 + gzip/tar przed Fazą II; tar archive bez `--ignore-failed-read`/rc=1; artefakty restore bez cichego warn; test-archive-verify-integrity
- Fix: SECURITY restore — authorized_keys bez follow symlinków `~/.ssh`; `--files-only` nie rusza konta Unix; test-restore-ssh-symlink
- Fix: `hm_dbs_for_site` — bez prefix-match short*; źródło `.dbs`/manifest; restore odmawia cudzej DB (panel-agnostic); `--force-foreign-db`; test-backup-db-ownership
- Fix: archive — bazy z `.{domena}.dbs` zawsze w dumpie; guard DROP⊆dump; odmowa PG bez pg_dump; sha256 w raporcie uploadu; test-archive-wizard-db
- Fix: SECURITY users del — UID_MIN/konta usług/właściciele serwisów; `userdel -r` tylko dla czystego `/home/<login>`; test-users-del-protect
- Fix: clone — odmowa nadpisania istniejącego celu bez `--overwrite`; confirm_critical + snapshot; test-clone-staging
- Fix: mysql default DB — bez prefix-match (wspólne `hm_dbs_for_site`); test-mysql-default-db
- Fix: site new — skrót usera jak CyberPanel (cała domena, 8 znaków); auto-user przy kolizji → unikalny wariant (`shop2t1`); MySQL odmawia cudzej/istniejącej bazy poza resume; test-site-wizard-base
- Fix: webs delete — DROP z `.{domena}.dbs` tylko baz wyłącznych i w planie; `hm_del_db_owned_by_other` widzi cudzy manifest; test-delete-manifest-db-owner
- Fix: `hm_os_web_group` — po OLS wykrywa nginx/apache (`WEBSERVER` / żywy worker) → `www-data`/`nginx`/`apache` zamiast `nogroup` (403 po clone/restore); test-os-web-group
- Fix: archive/restore — `webserver.tar.gz` + `php-fpm.tar.gz` + `meta.tar.gz` (nginx/apache); restore z walidacją; reload stack-aware (nie OLS na nginx); test-archive-restore-nginx
- Fix: backup local --keep — chroni `type=archive`, kasuje uszkodzone poza limitem N, `rm -rf -- ${base:?}/${s:?}`; ostrzeżenie overlap z RCLONE_REMOTE; test-backup-local-keep
- Fix: backup restore — walidacja gzip/tar przed zmianą; staging→rsync (`--delete` przy `--overwrite-files`); Unix po plikach; dump DB `gzip -t` przed importem; test-restore-atomic
- Fix: backup restore-full — bez `--overwrite-db` pomija niepuste bazy; `gzip -t` + rc≠0 przy błędzie; `backup restore` szuka też `full/<stamp>/sites/<d>`; test-restore-full
- Fix: docker compose update rollback — zapis tag+imageID+repoDigest; `docker tag <ID> <tag>` przed pull; bez `continue` omijającego retag; test-docker-ops
- Fix/Sec: firewall remove from:IP — dokładna kolumna From (nie podciąg); CSF zdejmuje `from:` przed csf -ar; test-ufw-from-match
- Fix: webs delete — meta (manifest/.dbs/stan) bez `resources.ndjson`; ostrzeżenie wg liczby baz; `site new` przy stale manifest → rc≠0; test-site-lifecycle / test-site-wizard-base
- Fix: site new MySQL — bez `HM_MYSQL_CREATE_PASS` unbound; istniejąca baza (nie resume) → rc≠0 + rollback; resume nie nadpisuje pustym hasłem; test-site-wizard-db-env
- Fix: backup restore — CP: zachowaj child/DB spoza snapshota (re-link; `--prune-cp-extra`); SSL: whitelist + nowszy `notAfter`; test-restore-cp-ssl
- Fix: backup/restore pliki — tar `--acls --xattrs --sparse` (gdy dostępne); `chown -h` dla symlinków; test-backup-file-fidelity
- Fix: backup verify — `latest`→stamp; chunki + `full/…/sites`; serwis bez DB ≠ FAIL; remote z `RCLONE_REMOTE`; awk `tolower`; test-backup-verify
- Fix: backup/restore DB — mysqldump `--events`; `db/<n>.create.sql` (charset/collation) przy restore; test-backup-db-fidelity
- Fix: mawk (Debian 12) — regex bez `{n}` w logs/mail/traffic/dns/ols awk; test-mawk-regex
- Fix: mail delete — Maildir→trash przed deleteEmail; rollback przy błędzie CP; purge dopiero po sukcesie; test-mail-accounts
- Fix: openvpn uninstall — nie usuwa cudzych reguł FW/masq (`FW_HAD_*`); ufw z komentarzem hmtools; test-openvpn-uninstall
- Fix: backup/archive — kolizja stampu, excludes bez globa, encrypt files+db, lokalny zapis `*.part`, purge tylko własny; test-backup-quality
- Fix: archive verify chunki — linia `files.tar.gz (joined)` w SHA256SUMS nie szuka pliku; suma po sklejeniu; test-archive-verify-integrity
- Fix: backup site/full — bez `local IFS=','` w `hm_backup_run_on_targets`; tar przez tablice argv; test-backup-targets
- Fix: restore-full `--system` — nie nadpisuje etc/passwd|group|shadow|gshadow; błąd tar ⇒ rc≠0; test-restore-full
- Fix: backup restore — kopia `.hm-pre-restore-*` przed rsync; `--overwrite-db` ⇒ dump pre-restore + DROP/CREATE (bez tabel spoza snapshota); test-restore-atomic
- Fix: backup local --keep — `gzip -t` files/DB (ucięty status=ok nie liczy się do N); test-backup-local-keep
- Fix: backup restore archive — chown home przed authorized_keys (po rsync root:root); `HM_SITE_PHP` z puli FPM; test-archive-restore-nginx
- Fix: test-site-manifest-journal — stub `id` + HOME dla idempotent; osobny case stale-manifest (rc≠0)
- Fix: restore/clone ownership — katalog serwisu + logs/releases/tmp → `user:webgrp` (nie degradacja do user:user); test-backup-restore-ownership
- Fix: backup local — `HM_BACKUP_FORCE_REMOTE` przeżywa `hm_load_config` w `hm_backup_site`; config przed planem; test-backup-local-force-remote
- Fix: docker compose update — rollback też przy błędzie `up -d` (nie tylko zły health); test-docker-ops
- Fix: backup verify — lokalny root z `RCLONE_REMOTE`; `--target` dowolny remote; `full` iteruje sites; `--weekly` bez domeny; stamp `-N` + status=ok; test-backup-verify
- Fix: backup restore — rsync staging→cel `-aHAXS` (ACL/xattr/sparse nie giną po tar); test-backup-file-fidelity
- Fix: backup restore CP — strip `id` ze wszystkich krotek extended INSERT; dump `--skip-extended-insert`; parsery multi-row; DELETE+INSERT+re-link w jednej transakcji; SSL `skip_live -eq 1`; test-restore-cp-ssl
- Fix: openvpn uninstall — `hm_os_firewall_remove` / ufw tylko przy `FW_HAD_PORT_RULE≠1` i komentarz `hmtools-openvpn`; firewalld bez końcowego remove przy HAD=1; test-openvpn-uninstall
- Fix: mail delete — rollback Maildir przy pustym stubie CP/Dovecot (`hm_mail_maildir_rollback`); bez chowania poczty w podkatalogu; test-mail-accounts
- Fix: site new `--runtime php` + nginx/apache bez `--php` — `php_on=1` + domyślna active (pula FPM); test-site-wizard-php
- Fix: clone — na nginx/apache `hm_clone_ensure_target_site` → `site new` (nie OLS `site create`/lsphp); test-clone-staging
- Fix: backup quality — `hm_backup_check_space /` (SC2120); ASCII cudzysłowy w restore (SC1111); `bin/hmtools` 100755
- Fix: restore-full `--system` — bez pakowania `.` (mktemp 0700 nie trafia na `/`); `--no-overwrite-dir`; pre-restore `system-*.tar.gz`; test-restore-full
- Fix: restore `--overwrite-files` — `rsync --filter=P` dla BACKUP_EXCLUDES; pre-restore ze slugiem + rotacja/miejsce; test-restore-atomic
- Fix: archive/restore nginx — `php=?` → skan puli + reload `phpX.Y-fpm` (bez fake OK); discovery FPM; test-archive-restore-nginx
- Fix: archive verify — SHA256SUMS + gzip/tar dla webserver/php-fpm/meta/ssl oraz db-accounts/unix-account/crontab/keys; test-archive-verify-integrity
- Fix: clone — PHP celu z manifestu/puli FPM (nie stałe 8.2 przy `HM_SITE_PHP=?`); bez `--php` gdy brak wersji; test-clone-staging
- Fix: site new — `hm_site_php_default_version` też security (stock 8.3/8.2); brak wersji ⇒ odmowa przed planem; test-site-wizard-php
- Fix: mail delete — hollow stub z plikami dovecot*; rollback scala foldery IMAP/subscriptions; test-mail-accounts
- Fix: backup verify — fabryczny `BACKUP_LOCAL_ROOT` nie zasłania lokalnego `RCLONE_REMOTE` (`HM_BACKUP_LOCAL_ROOT_EXPLICIT`); test-backup-verify
- Fix: restore bez rsync — potok tar→tar z `hm_backup_tar_meta_opts create` (ACL/xattr/sparse); test-backup-file-fidelity
- Fix: restore CP — dump bez LOCK TABLES; re-link FK przez placeholder (nie `src_id`); parser DB mawk-safe; test-restore-cp-ssl
- Fix: restore/clone ownership — wnętrze `public_html`/`releases`/`shared` → `user:webgrp` (nie `user:user`); test-backup-restore-ownership
- Fix: `bin/hmtools` — `git update-index --chmod=+x` (100755 w drzewie git)
- Fix: backup local — `--yes`/`-y` jako 3. arg `hm_confirm_plan` (nie krok planu); anuluj ⇒ rc≠0; overlap `local:/…`; test-backup-local-keep
- Fix: webs/discover — PHP tylko przy `runtime.type=php` (`hm_site_php_runtime_version`); python/dotnet ≠ kolumna PHP; test-discover-php
- Fix: backup restore — pre-restore w `/var/lib/hmtools/…`; legacy `.hm-pre-restore-<stamp>` (bez domeny) kasowane; `KEEP=0` bez kopii; test-restore-atomic
- Fix: docker compose update — `hm_docker_health_ok` czeka na `healthy` (`starting` OK); timeout/`unhealthy`/restart → rollback; stabilność bez healthchecka; test-docker-ops
- Feat: docker df / docker system df (`--verbose`) oraz docker prune `--all` jako `system prune -a` (osobno od zwykłego prune); opisy parametrów; test-docker-map
- Fix: backup restore bez rsync — kopia pre-restore `--same-owner --numeric-owner` (nie root:root); podpowiedź cofnięcia bez rsync; test-backup-file-fidelity
- Fix: archive verify — plik z `SHA256SUMS` pusty lub usunięty ⇒ rc≠0; manifest nginx/apache + PHP wymaga `webserver.tar.gz` / `php-fpm.tar.gz`; test-archive-verify-integrity
- Fix: restore-full `--system` — pre-restore tylko nadpisywanych plików (`--files-from`, bez całego `/var`); błąd kopii ⇒ dest nietknięty; test-restore-full
- Fix: restore `--overwrite-files` — `BACKUP_EXCLUDES` z `./` chronione tylko w korzeniu (`P_/tmp`), `*.log` bez kotwicy; test-restore-atomic
- Fix: archive/restore apache — `hm_site_web_apache_enable` (a2ensite/symlink); collect `sites-enabled`; test-archive-restore-nginx (8)
- Fix: site new apache — pakiet `hm_os_apache_pkg` (apache2/httpd); detekcja apache2ctl; `a2ensite` w apply_file; test-vhost-templates
- Fix: site --child-of / clone staging — `hm_site_manifest_user` (top-level, nie DB); odmowa gdy user nie istnieje; test-site-wizard-base
- Fix: restore CP — `--skip-disable-keys` + filtr ALTER KEYS; escape `\'` w strip/remap; sprzątanie sierot placeholder; test-restore-cp-ssl
- Fix: docker compose update — oneshot `exited 0` + restart no/on-failure nie psuje health; test-docker-ops
- Fix: restore-full `--system` — pre-restore `system-*.tar.gz` 0600 / katalog 0700; retencja; harden starych 0644; test-restore-full
- Fix: site new apache — `a2enmod` proxy/proxy_fcgi/setenvif/headers przed walidacją; plan bez nginx-only server_tokens; test-vhost-templates
- Fix: docker compose update — pomija kontenery `com.docker.compose.oneoff=True` (compose run) w health/digest/resolve; test-docker-ops
- Fix: restore-full `--system` — `BACKUP_PRE_SYSTEM_KEEP=0` bez tworzenia archiwum (jak pliki); bez mylącego „kopia →”; test-restore-full
- Fix: backup restore — user z manifestu/`site_user` (nie root ze stat HOME); odmowa bez chown; preflight `gzip -t` dumpów przed plikami; discover: manifest przed stat; test-backup-restore-ownership
- Fix/Sec: clone — po utworzeniu DB zapis `.{cel}.dbs` + odświeżenie manifestu (webs delete DROP stg_*); test-clone-staging
- Fix: docker compose update — oneshot (exited 0) tylko bez `Config.Healthcheck`; z healthcheckiem → FAIL/rollback; test-docker-ops
- Fix: cron monitor add — walidacja `--every`/`--grace`/`--user`; status: uszkodzony wpis → alert + continue (bez crash arytmetyki); test-cron-monitor
- Fix/Sec: access ssh keys add — odrzucenie `\n`/`\r` + kotwica końca regexu; users `--key` ten sam filtr; test-access-keys
- Fix: clone — niedokończony cel (brak vhosta) → resume/`site new --adopt` zamiast „używam”; sukces tylko z vhostem; test-clone-staging
- Fix: site new — globalny `alloc.lock` (user+DB); ponowny unique pod lockiem; cichy userdel przy braku konta; test-site-wizard-base
- Fix: backup restore apache — `hm_site_web_apache_ensure_modules` przed enable/validate (php-fpm/proxy); test-archive-restore-nginx
- Fix: mysql create — preflight chronione/istniejące konto przed CREATE DATABASE; rollback DROP DATABASE/USER przy fail CREATE USER/GRANT; test-mysql-create-preflight
- Fix: clone — `hm_clone_target_vhost_ok` przez `hm_site_web_conf_path` (nginx/apache + sites-enabled), nie tylko OLS `hm_vhost_conf_path`; test-clone-staging
- Fix: users — fallback regex w `hm_users_filter_valid_keys` jak access (pełne typy ssh-ed25519/…, nie `ssh-[[:space:]]+`); test-users-sudo
- Fix: cron monitor add — max 7 cyfr w `--every`/`--grace`; limity 30d/7d; bez overflow/ujemnych sekund; test-cron-monitor

## [v0.1.15]

- Fix: chrome clean — `SingletonLock` przez `-L` (wiszący symlink); test lock bez cmdline
- Fix: site new W09 — walidacja `--image`/`--container-port`/`--out`; compose bez privileged/network_mode; build przez `runuser`
- Fix: `run-tests.sh` → `exec bash run-all-tests.sh` (+x w indeksie) — bez Permission denied na świeżym klonie
- Fix: maintenance — ExecStart bez `\`; timer `*:0/5`; `run-scheduled` wykonuje `reboot.at`; `REQUIRE_BACKUP` w env + check przy run
- Fix: ratelimit — whitelist CSF/ufw (komentarz hmtools); `geoip allow` bez DB odmawia + guard `!^$`; `geoip off`; f2b `port=http,https`
- Fix: system locale fix (RHEL) — glibc-langpack + localedef, bez `localectl set-locale`; rc≠0 przy fail; hostname set aktualizuje 127.0.1.1 w `/etc/hosts`
- Fix: fleet — remote `printf %q` + reject metaznaków; destrukcyjne na całej linii; report `issues` (+fallback `issue`); bez SC2259 (python <<<body)
- Fix: webs delete — reload wg webserver z manifestu (nginx/apache ≠ ols); bez fałszywego „OLS przeładowany”
- Fix: metrics/security ports — `ss` adres z `$5`; disk `--json` z `df -PT` (fstype≠device)
- Fix: dashboard OLS — vhost `hmtools-dashboard-*` + listener 127.0.0.1; detach bez zmiany ownera; htpasswd stdin
- Fix: vuln wp — feed/API z `\x1f` / `cut -f` (puste CVE nie znika z raportu)
- Fix: openvpn Tab — klienci z `hm_ovpn_pki` (`…/server/hm/pki`); pomija CN server/ca
- Fix: openvpn audit — fail2ban `<ADDR>`; ca rotate: cert/key dopiero w finish; CRL merge obu CA
- Fix: openvpn restore — merge revoke po serialu (nie CN); pełna linia R z datą; tar z umask 077
- Fix: openvpn config — `full`+IPv6: `redirect-gateway ipv6` / `block-ipv6`; keepalive raz z state
- Fix: openvpn client show/list — sesja z `hm_ovpn_status_file`; kick `grep -F` + rc≠0 bez management
- Fix: ufw remove — dokładny token To (80 ≠ 8080); whitelist z comment hmtools; remove from:IP rc≠0 gdy brak reguły
- Fix: site ops — rollback firewalla woła `hm_os_firewall_remove`; port 1–65535
- Fix: deploy release — build przez `runuser` (nie root); rollback failed stamp tylko z `--force`
- Fix: openvpn install — domyślnie `MODE=full` + `redirect-gateway` (split tylko przez config set)
- Fix: testy site-* — `scripts/lib-test-site.sh` (kolejność jak hmtools); memory OOM hermetyczny; node runuser bez fikcyjnego usera
- Fix: dns expiry — data z `eventAction=expiration` (nie registration); `--all` z manifestów/webs + apex
- Fix: traffic — day≠month (logi 24h/30d + vnstat/proc); domena nie z IP CF; `--since` CLF; spikes + „brak skoków”; numfmt
- Fix: mail senders — raz na queue ID; tylko SASL/pickup; `--since` filtruje syslog; bez zewnętrznych from=
- Fix: vhost nginx — `server_name` z `www.<domena>` (jak OLS vhAliases); Node bez podwójnego zapisu vhosta (W06)
- Fix: memory oom — `journalctl -k --since` bez `-b`; filtr `-- No entries --`; fallback kern.log/dmesg; test bez fixture
- Fix: site new W07 — domyślny wsgi per framework (flask/fastapi/django); placeholder w `current/`; snippet static bez vhosta
- Fix: cf — `hm_cf_zone_id` szuka strefy po sufiksie (subdomena → parent); test mock dla `shop.example.com`
- Fix: config history — szersza denylista sekretów (cyberpanel/postfix/pdns/ssl/private) + skan `password=` → `.meta` + `.gitignore`
- Fix: logs search — `--since`/`--until` po czasie linii CLF (awk); filtr IP/URL/status w jednym awk (także `.gz`)
- Fix: mysql revoke/passwd/users — REVOKE bez „ALL, GRANT OPTION”; passwd wymaga TTY/`--secret-file`; EMPTY WARN; granty z `mysql.db`
- Fix: users — klucz przed useradd + rollback; tylko https; filtr ssh-keygen; chage bez `|| true`; prompt „użytkownika”
- Fix: clone/umask — `hm_dotnet_write_secret` zapisuje w `( umask 077; … )` (bez przecieku na REPL)
- Fix: report weekly — humanize Certyfikaty/Dysk; issue bez false positive (high=0/FAIL=0/fail2ban); pełny escape JSON; Ruch przez numfmt
- Fix: site new W06 — `--runtime node` bez `--node`; `lts`/`current`; bez vhosta z Node; `.nvmrc` bez chmod HOME; placeholder=`node server.js`
- Fix: site new W05 — Composer: pobranie+SHA-256+`--version` w tmp roota, potem `install -o user` (bez TOCTOU w HOME)
- Fix: site new W04 — po `--ssl` blok `listen 443` + redirect; Node/Python nie piszą vhosta (tylko snippety dla W04)
- Fix: webs delete — user z `site new` znika tylko przy `user_created=true` i braku innego serwisu; istniejące `--user` zostaje
- Fix: openvpn client renew — `--days` jako `EASYRSA_CERT_EXPIRE`; Easy-RSA 3.0 też robi `gen-crl` i kopię `hm/crl.pem`
- Fix: openvpn install — NAT `enable --now` + sprawdzenie MASQUERADE; CSF `csf -r`; `--yes` bez `--endpoint` wykrywa IP albo odmawia (bez `vpn.example`)
- Fix: site new --redis — `REDIS_PREFIX`/`CACHE_PREFIX`/`KEY_PREFIX` w `.env` (ACL prefiks); ACL bez SCAN/RANDOMKEY/DBSIZE; release rejestru pod flock

## [v0.1.14]

- Fix: chrome clean — `hm_chrome_path_in_use` wykrywa `--user-data-dir=` i SingletonLock (PID); test path-in-use
- Feat: `system` — status NTP/chrony/timesyncd, strefa, hostname/FQDN/rDNS, locale; time sync on, timezone set, hostname set (CyberPanel SSL), locale fix; ostrzeżenia offset>1s / rDNS≠hostname; test-system-time-locale (HM_SYSTEM_*)
- Feat: start hmtools — lekki WARN gdy LANG=C/POSIX
- Feat: `ratelimit` / `protect wp` / `geoip` / `bots` — limity per ścieżka (OLS), ochrona wp-login/xmlrpc + stub Fail2Ban, blokada/allowlista krajów, weryfikacja Googlebot/Bingbot (DNS), IP sesji i firewall whitelist poza limitami; test-ratelimit-protect
- Feat: `fleet` — multi-server (add/list/remove/test, run równoległy z limitem/timeout, health/update/backup/ssl/report ze zdalnego `--json`); inwentarz 0600, SSH klucze + StrictHostKeyChecking, potwierdzenie komend destrukcyjnych; `update check --json`; test-fleet (HM_FLEET_SSH mock)
- Feat: `maintenance` — okno serwisowe, schedule update/reboot (tylko w oknie), post-check + notify, livepatch; test-maintenance (mock systemctl)
- Feat: `doctor` (+ `--json`) — autodiagnoza instalacji; `scripts/run-all-tests.sh` (timeout/`--only`); CI na push/PR do `develop` (bash -n, shellcheck, testy user+root); `_stubs.sh`
- Feat: site new W09 — `--runtime static|--spa` (auto vhost, placeholder/build), `--runtime docker --image` (compose `127.0.0.1`, undo `compose-down`); test-site-wizard-static-docker
- Fix: vuln — zapis findings z separatorem `\x1f` (puste CVE nie przesuwa kolumn / „naprawa:”); test os bez CVE
- Fix: test-ssl-issue — `-subj` po OSTYPE (MSYS `//CN=` vs Linux `/CN=`) + fallback gdy subject pusty; wykrywanie self-signed na Linuksie
- Fix: metrics export — chmod 0644 przed mv (node_exporter); brakujące certy → `hmtools_cert_present 0` bez `days_left`; `--textfile` tylko `*.prom` + odmowa obcych plików
- Feat: dashboard session — panel na czas SSH (vhost OLS + htpasswd, trap EXIT/HUP); publish: hash auth, backup vhconf, allow IP/CIDR/IPv6, mapowanie listenera
- Fix: clone/wp/mail/dashboard — `umask 077` tylko w podpowłoce przy zapisie hasła (bez przecieku na REPL); test umask-no-leak
- Feat: users — list/add(--key)/lock/unlock/expire/del, sudo grant|revoke (visudo -c), audit UID0/puste hasła/NOPASSWD; ochrona root/sesji; test-users-sudo
- Feat: mysql users/grant/revoke/passwd/slow/tune — ochrona kont systemowych, hasła przez plik 0600 + hm_print_secret, tune tylko doradza; test-mysql-users-tune
- Feat: logs search + rotate — IP/URL/status/site/.gz, --count-by; rotate status/fix (logrotate -d, journald SystemMaxUse); test-logs-search
- Fix: ssl purge LE — tylko dokładna domena (a.pl ≠ a.pl.bak), symlink katalogu bez podążania; test-ssl-issue (detect/status/purge) zielony
- Fix: hm_os_firewall — CSF udp→UDP_IN/UDP6_IN (tcp→TCP_IN/TCP6_IN); ufw remove tylko ALLOW z komentarzem hmtools (deny i obce allow zostają); domyślny comment hmtools
- Fix: site W13 — webs delete: sites-enabled przed available, systemctl disable+daemon-reload, DROP z .dbs, cleanup manifest/resources/state, reload nginx/fpm; site runtime php/node realny switch + odmowa symlinków; test-site-lifecycle
- Fix: webs delete — dokładna allowlista vhost/unit (realpath -m), kasowanie symlinku sites-enabled bez podążania; resources/.dbs 0600; zapisy w HOME przez write_nofollow
- Fix: site new --redis — unikalne REDIS_DB (globalny rejestr), ACL bez FLUSHALL/CONFIG/KEYS, wyłączenie default nopass
- Fix: report weekly — czytelne sekcje z JSON, Usługi przez services/systemctl, Kopie ze snapshotów (nie pomoc target)
- Fix: site new Node — port przed nvm, `.nvmrc` w HOME+app, chown app/, unit `hm-app-<domena>`, enable --now, undo user/port
- Fix: site new PHP — Composer SHA-256 (nie 404 sha384), chown usera, reload FPM, undo puli przywraca .hmbak, wersja w manifeście
- Fix: site new www — odmowa nadpisania vhosta, SSL realnie (acme/certbot), wspólny port Python↔proxy, reload po delete
- Fix: site new W03 — chown HOME (.config/app), child dziedziczy usera rodzica, istniejący --user = shared
- Fix: openvpn revoke/renew — blokada ca/server, revoke-renewed+CRL, mgmt kill z timeout/quit, check via openssl enddate
- Fix: site new W02 — journal per domena (bez kolizji prefiksu), odmowa vhost/FPM bez --adopt, undo userdel/port, flock, resume idempotentne, resources/ports po rollback, runtime.version
- Fix: openvpn client — export --all pomija server/CA, brak fałszywych certów poza testem, walidacja --static-ip, client_exists bez regex
- Fix: openvpn install — odmowa reinstall/init-pki, CRL w hm/, foreign *.conf, PREV_FORWARD z sysctl, FW z backendu, rollback sysctl/tls
- Fix: deploy — podkomendy log/config/release/rollback przed gałęzią clone-deploy (regresja „Produkcja log”)
- Fix: dns watch — domyślne ścieżki /var/lib/hmtools/dns, żywy RDAP/dig gdy brak fixture
- Fix: traffic — vnstat/`/proc/net/dev`/`ss`/logi OLS bez env; combined+cf=; mktemp poza katalogiem logów
- Fix: mail spam/senders/quota/dmarc — dedup user+dzień (`grep -Fx`), domyślne logi/doveadm, DMARC minified, „brak danych”
- Docs: site-wizard — SSL MVP (`--ssl` = acme/certbot jak `ssl issue`), flaga w tabeli
- Feat: `ssl renew [domena]` jako główne odnawianie (alias `renew-ssl`); help issue vs renew; podpowiedzi z `[domena]`
- Fix: OLS proxy Node — unikalny extprocessor, vhAliases tylko z www, Proto wg SSL, regex `/.env`, tuning/cache, map w httpd_config
- Fix: site new .NET — realna instalacja (hm_pkg / dotnet-install.sh) przed verify; unit w journalu; worker `current/<dll>`
- Fix: memory — mkswap/swapon, tylko swap hmtools, zram/modprobe, sysctl orig+live, virt detect, OOM z journalctl
- Fix: site new Python — prawdziwy venv, port z rejestru, SECRET_KEY bez duplikatu, unit w journalu, /static po proxy
- Fix: cf — zone ID (`/zones?name=`), DNS POST/PATCH/DELETE, attack-prev, access_rules `configuration`, realip include bez 0.0.0.0/0, umask w subshell, ochrona własnego IP
- Fix: docker compose — `-p`/`-f` z labeli, digesty z inspect, rollback (tag + force-recreate), health bez samej flagi testowej, redakcja wartości, audit/updates z `ps`/`inspect`
- Fix: cron-run/monitor — nazwy bez `.`/`..`, lock PID+flock (stale→OK, zajęty→rc≠0+alert), timeout zabija grupę (setsid), szersza redakcja, bez trap RETURN
- Fix: config history — bezpieczny rollback (cat-file, tmp+mv, absolutny dest, allowlista), bez `--yes`, sekrety (gshadow/hmtools.conf/token/debian.cnf), usuwanie znikniętych plików z repo
- Docs: openvpn — gwarancje architektury (brak reinstall/init-pki, CRL w `hm/`, force nie rusza obcego crl); checklista Ubuntu
- Fix: openvpn doctor — easyrsa jak install (PATH + `/usr/share/easy-rsa`), PKI z stanu / `…/hm/pki`; docs uninstall (kopia PKI, `--force`)
- Fix: openvpn ca rotate — bez podwójnego `server`, hm.conf dopiero po sukcesie, pending blokuje re-rotate, finish przepina PKI w stanie; fail2ban port/proto ze stanu
- Fix: openvpn backup/restore — zaufane ścieżki (bez `rm` z archiwum), odrzucenie symlinków, merge revoke, zachowanie `hm.conf`, legacy wymaga ca.crt/index.txt
- Fix: site new W12 ops — przed COMMIT; rollback bez `hm-app-*`; firewall soft-fail + usuwanie reguły przy delete; `hm_site_app_unit_name`; PHP z `HM_SITE_RUNTIME_VERSION`
- Fix: openvpn config — DNS/IPV6/MODE w stanie install; fw para port+proto; NAT/ccd po SUBNET; backup bez PKI + prune; `config set routes`; remove tylko ALLOW
- Fix: deploy releases — odmowa symlinku `releases`/stamp; status nofollow; prune pod home; populate+build+health przed switch; rollback tylko status `ok`
- Fix: openvpn status/who/kick — ścieżka statusu z `hm.conf`; kick rc≠0 bez pliku/CN; licznik klientów bez CN=server
- Fix: openvpn uninstall — pełna kopia przed usunięciem; PREV_FORWARD tylko z manifestu; --force bez PKI/ccd; strip markerów z trybem; ufw delete; export allowlista

## [v0.1.13]

- Fix: `ssl issue` przed issueSSL czyści live/archive/renewal, gdy cert jest self-signed
- Fix: `ssl` oznacza SELF-SIGNED; `ssl acme-update` odświeża acme.sh (CA Let's Encrypt); bez self-signed
- Feat: `dashboard build` — statyczny HTML z `--json`, nasłuch tylko na loopback
- Feat: `--json` list i statusów oraz `metrics export` (atomowy plik Prometheus)
- Fix: `chrome clean` kasuje zweryfikowaną ścieżkę; `chrome ps` obcina znaki sterujące i hasło proxy
- Fix: `hm_visible_len` liczy znaki w C.UTF-8, a testy tabel ładują `ui.sh`
- Feat: `config track` — lokalne repo, rollback pliku i pominięcie sekretów
- Feat: `cron-run` i `cron monitor` — lock, timeout, redakcja stderr i alert braku
- Feat: `dns expiry`/`drift`/`dnssec` — cache RDAP, diff rekordów i alert health
- Feat: `cf` — token w pliku, real IP OLS, purge, DNS i Under Attack
- Feat: `docker compose update` — zapis digestów, rollback i audyt restart/health
- Feat: `traffic sites`/`spikes` — log strumieniowo, adres cf= i sekcja w report weekly
- Feat: `memory oom`/`swap`/`sysctl` — mapa strony, fstab i rollback profilu
- Feat: `mail spam`, `senders`, `quota` i `dmarc` — próg wysyłki, dedup, odrzut XXE
- Docs: układ modułu `openvpn` — pliki, stan jako źródło prawdy, kolejność prac
- Feat: `openvpn status`/`who`/`log` — tabela klientów, błędy journala i alert health
- Feat: `openvpn config set` — render ze stanu, kopia, rollback i stałe IP w ccd
- Feat: `openvpn backup` — archiwum z manifestem, fail-closed na cel zdalny, rollback restore
- Feat: `openvpn audit`, `fail2ban` i `ca rotate` — odczyt, jail i bundle CA
- Feat: `openvpn uninstall` — kopia PKI, zwrot ip_forward, bloki spoza markera zostają
- Feat: `openvpn` w REPL — status, doctor, Tab klientów, docs i testy mock
- Feat: vhost OLS dla Node — nagłówki proxy i pytanie o wolny port
- Docs: `site new` — kolejność prac, MVP i flagi Python oraz .NET
- Feat: `site new` runtime Python — uv, gunicorn, statyki Django i Celery
- Feat: `site new` runtime .NET — kanał LTS, unit Kestrel, blokada mieszanych feedów
- Feat: `deploy release` — atomowe current, healthcheck bez przełączenia, webhook 403
- Fix: testy monitor, backup verify, openvpn i chrome na Linuksie; runner `scripts/run-tests.sh`
- Fix: `site new` operacje — systemctl enable, binarka z manifestu, logi i firewall
- Fix: `site doctor` — odczyt zasobu tylko z allowlisty, lista zasobów odrzuca symlink
- Fix: `openvpn install` — easy-rsa z EASYRSA_PKI, losowy tls-crypt, pełny hm.conf i realny systemctl
- Fix: `report weekly` — sekcje z komend stats, audit, monitor, vuln i backup; HTML escapuje `& < > "`
- Fix: `openvpn client export` — klucz tls-crypt i endpoint z pliku stanu install, odmowa pustego profilu
- Fix: `openvpn client renew` — pełny profil 0600, socket management i restart `openvpn-server@hm`
- Fix: `monitor http` — dni TLS z certyfikatu, kody curl 35/51/60 jako błąd TLS
- Fix: `site new` — błąd PHP/vhost cofa journal; undo bazy i vhosta bez powłoki
- Fix: `site new` — katalogi serwisu należą do usera, dysk z df, port 80/443 nginx nie jest ostrzeżeniem
- Fix: `site new --webserver nginx` — vhost w sites-enabled; `--runtime static` bez proxy i bez portu
- Fix: `site new --php` — listen.owner to user WWW, lista wersji z repo OS, brak gpg doinstalowuje gnupg
- Fix: `site new --runtime node` — instalator nvm jest w HOME usera (0500) po sprawdzeniu SHA-256; błąd cofa journal
- Fix: `site new` / `webs delete` — manifest i lista zasobów poza HOME; kasowanie tylko ze allowlisty, bez symlinków
- Fix: `chrome test` — timeout ogranicza headless właściciela binarki i nie trafia do argv Chrome
- Feat: `site new` — cron/timery, workery kolejek, logrotate, health i firewall bez publicznych portów aplikacji
- Feat: `site runtime` / `site doctor` / `webs delete` — zmiana wersji z cofnięciem, dryf manifestu i usuwanie zasobów kreatora (współdzielone zostają)
- Feat: `site new` — `--json` dla `--dry-run` i `site show`, alias `new-site`, testy mock i `docs/site-wizard.md`
- Feat: `chrome tabs` / `open` / `tab close|activate` — karty CDP tylko na loopback (127.0.0.1, localhost, ::1); bez `webSocketDebuggerUrl` w wyjściu
- Feat: `chrome disk` / `clean` — stare buildy Puppeteer (zostaje działająca binarka), cache profilu i śmieci w /tmp; domyślnie dry-run, `--execute` kasuje po potwierdzeniu
- Feat: `chrome ps` / `restart` / `log` / `cdp` — proces, nasłuch portu, restart znanych unitów headless, journal i metadane protokołu
- Feat: listy wielokolumnowe (`wp sites`, `webs`, `node`, `ssl`, `mail`, `dns`, `docker`, `pm2`, `php`, `health`, `security`, `backup`, `chrome tabs`) — szerokość kolumn z treści, długa domena nie spycha kolejnych pól
- Feat: `site new` — MySQL/MariaDB, PostgreSQL, Redis, SQLite oraz sekrety w `shared/.env` (0600); `site env` maskuje wartości
- Fix: `mysql create` — hasło przez `hm_print_secret` (tryb quiet zwraca je do zmiennej i nic nie wypisuje)
- Feat: `site new` — runtime Node.js (nvm z tagu i sumą SHA-256, corepack, PM2 albo systemd, nasłuch 127.0.0.1)
- Feat: `site new` — runtime PHP (lista wersji, repo sury/ondrej/remi po zgodzie, pula FPM per serwis, Composer SHA-384)
- Feat: `site new` — vhost OLS/nginx/apache z szablonu, rejestr portów i reload dopiero po walidacji
- Feat: `site new` — preflight OS, domena i aliasy, user systemowy, układ katalogów (umask tylko w kroku)
- Feat: `site new` — manifest serwisu bez haseł, journal z `--resume`/`--rollback`, profile JSON/YAML
- Feat: `lib/wizard.sh` — kroki kreatora (wstecz, anuluj, podsumowanie, `--dry-run`, tryb bez TTY)
- Feat: `openvpn client revoke` / `renew`, `crl update`, `check --notify`, cron ważności certyfikatów
- Feat: `openvpn client add` / `export` / `list` / `show` — profil `.ovpn` bez klucza w logu
- Feat: `openvpn install` — PKI, `hm.conf` (tls-crypt, AES-256-GCM), NAT; brak tun albo obca konfiguracja zatrzymuje start
- Feat: `report weekly` — raport stanu mailem i JSON na webhook, bez sekretów
- Fix: `chrome` / `detect` — binarka z katalogu użytkownika (Puppeteer, unit) nie jest uruchamiana jako root; wersja z nazwy katalogu, pliku VERSION/abi albo CDP
- Feat: `vuln os` / `wp` / `eol` — poprawki security, wtyczki i motywy WP oraz EOL; `--json` bez tokenu API w argv
- Feat: `integrity wp` / `baseline` / `check` — checksumy WP jako user strony, baseline sha256 i raport zmian; `update` może odświeżyć baseline po potwierdzeniu
- Feat: `security events` — alerty SSH, sudo/su, UID 0 i authorized_keys; każde zdarzenie raz, bez sekretów w treści
- Feat: `security audit` — wynik 0–100 i komenda naprawy; `--fix` nie zapisuje sshd
- Feat: `backup verify` — próbny restore do katalogu tymczasowego i bazy `hmtools_verify_*`; uszkodzony tar, pusty dump i zły klucz dają alert
- Feat: `stats` — historia metryk hosta i stron (wykres, min/avg/max/p95); surowe 48 h, potem 15 min, retencja 90 dni
- Feat: `monitor http` — kod, czas, keyword i pętla przekierowań; jeden alert i komunikat „wróciło”; hasło basic-auth nie wchodzi do logu
- Fix: `mysql create` i `clone --basic-auth` — hasło przez `hm_print_secret`; bez TTY operacja staje przed zmianą albo idzie do `--secret-file`

## [v0.1.12]

- Fix: `node sites` — wersje nvm/npm z plików (bez source `nvm.sh` i bez `npm --version` jako root); aktualizacja nvm bez `git -c safe.directory`
- Fix: `access ssh/ftp passwd`, `wp admin-reset` / `wp install` — hasło przez `hm_print_secret` (nie echo do applog); redakcja linii `Hasło:` w `hm_log_stream_to_file`
- Fix: `backup restore` child — wyjątek DB tylko z configu w korzeniu docroot tara (nie z zagnieżdżonego `wp-config` mastera); tar bez tego configu nie używa `databases_from_site_config`
- Test: `test-site-create` — asercja placeholdera `index.html` (HTTP 200 na żywym OLS)

## [v0.1.11]

- Fix: `backup` child — wyjątek DB z tar (nie forgeable manif.); archive childa z CP bez vhRoot → docroot childa / ODMOWA
- Feat: `node` — nvm/npm per serwis (katalogi `.nvm`/`.npm`), porównanie z najnowszą wersją, `update nvm|npm`; alias `node` odpięty od `pm2`
- Feat: `wp cli-info` / `wp cli-update` — phar w `lib/wp-cli/` (SHA-512); instalator pobiera go tylko gdy pliku nie ma, `cli-update` jest jedyną podmianą
- Fix: `backup restore` child po archive — wyjątek DB z manif. `databases_from_site_config` / wp-config w tar (live DOCROOT po archive znika)
- Fix: `hm_detect_docker` — bez stdout (psuje `$(find_site)`); regresja w `test-docker-map.sh`
- Fix: `dns add TXT` — SPF `-all` nie jest flagą; strip cudzysłowów; DKIM check wymaga v=DKIM1+p=
- Fix: `mail add|passwd` — `hm_print_secret`; CyberCP python + plik 0600; bez fallbacku `cyberpanel --password` (ps)
- Fix: `deploy rollback` — rsync --delete --checksum (1:1 treści; nie pomija przy tym samym size+mtime)
- Fix: `mail queue delete` — walidacja QID + obecność w kolejce; `mail check` bez dig → „pominięto”
- Fix: `waf whitelist` — exclusions po confirm + rollback; zachowanie `--uri`; ID poza CRS; `--yes`
- Fix: `malware quarantine` — unikalne ID (mktemp), bez nadpisywania manifestu; rc≠0 gdy nic nie przeniesiono
- Fix: `alias remove` — nie usuwa domeny głównej / obcego aliasu; mapa OLS chroni token mastera
- Fix: `services` — stan failed bez doklejania `unknown` (kolor + tabela)
- Fix: `backup --targets` fallback + `rc≠0` gdy 1. cel padł (mimo OK fallback); `inc restore` abs; confirm domain-first
- Fix: `notify setup` — `printf %q` + twardsza walidacja URL; curl -K; dedup clear po udanym backup
- Fix: `limits set` — limity OLS extprocessor gdy lsphp poza user.slice; WARN dla --cpu/--io na OLS
- Fix: `security ssh set port` — rollback 120 s przez `systemd-run` / `setsid` (SIGHUP-safe); stuby testów firewall/ip-valid; `test-services-logs` bash -n
- Feat: `dns` — strefy PowerDNS (list/add/edit/delete/export), `dns check`; ssl → `dns check`; test `test-dns-zones.sh`
- Feat: `mail add|passwd|delete|forward|catchall` — skrzynki CyberPanel CLI + przekierowania/catch-all; test `test-mail-accounts.sh`
- Feat: `mail` — kolejka Postfix, logi, check SPF/DKIM/DMARC/PTR/TLS, dkim generate, DNSBL; test `test-mail-diag.sh`

- Feat: `clone` / `staging` / `deploy` — kopia strony (rsync+DB), staging noindex/basic-auth, deploy ze snapshotem+rollback; test `test-clone-staging.sh`

- Feat: `security waf` / `waf whitelist` — ModSecurity (OWASP/Comodo): status, audit log, mode, rules; whitelist per vhost; test `test-security-waf.sh`

- Feat: `security malware` / `malware` — ClamAV/Imunify/maldet, kwarantanna+restore, schedule; test `test-security-malware.sh`

- Feat: `wp` — WP-CLI (runuser + LSPHP); update ze snapshotem/smoke/rollback; search-replace dry-run; test `test-wp-cli.sh`
- Feat: `site create` / child / `alias` — CyberPanel `createWebsite|createChild` + OLS fallback; kolizje/rollback/SSL; test `test-site-create.sh`
- Feat: `health --ram|--cpu --live [--interval N]` — live top (min. 2 s; q/Ctrl+C)
- Feat: `services` + `logs system` — status/restart stosu; logi mail/ftp/auth/… (Debian+RHEL)
- Feat: `backup targets`/`local`/`inc` — cele rclone (S3/B2/SFTP), lokalne, restic; multi-cel
- Feat: `suspend`/`unsuspend`/`openbasedir` — 503 + maintenance, allow-ip, `webs --suspended`
- Feat: `notify` + `health watch` — e-mail/webhook (dedup/recovery), alert nieudanego backupu, progi dysk/SSL
- Feat: `limits` — cgroup (CPU/RAM/IO/tasks) + quota dysku/inodów per strona; du-cache; `check`/`set`/`clear`
- Feat: `firewall` + `security ssh set` — reguły ufw/firewalld/CSF, ochrona SSH/sesji, zmiana portu z auto-rollback 120 s
- Feat: `git`/`deploy` — attach repo, klucz deploy, pull+build (whitelist)+reload, rollback; dirty bez `--force` blokuje
- Feat: `vhost`/`rewrite`/`headers`/`cache settings` — bezpieczna edycja vhconf (stamp bak, walidacja, rollback) + presety
- Feat: `docker` — kontenery + mapowanie proxy OLS, compose, prune (dry-run / volumes critical); `hm_detect_docker`
- Feat: `update` — check / security / packages / ols / cyberpanel / auto-security (lib/pkg security API, snapshot, verify)
- Feat: `ssl issue` / `hostname` / `mail` / `self-signed` / `diagnose` (pre-check DNS+HTTP, wildcard DNS-01, CyberPanel CLI)
- Fix: `backup restore` / `restore-full` — `.enc` bez passphrase → stop przed zmianami (rc≠0)
- Fix: `test-access-ssh-toctou.sh` / `test-backup-restore-ownership.sh` — SKIP przy uid=0; SC2115 w `delete.sh` (`${OLS_VHOSTS:?}`)
- Fix: `backup restore` CyberPanel — mapowanie FK `website_id`/`master_id` dla INSERT complete-insert (pozycje w VALUES); import fail → rc≠0
- Fix: `backup archive` child — tylko bazy z configu DOCROOT (nie bazy mastera „confirmed shared”)
- Fix: `hm_cyberpanel_dbs_for_domain` — bez UNION child→DB mastera; heurystyki przed user-match
- Fix: `backup restore` — odmowa importu DB innej żywej domeny (ochrona mastera; wyjątek config DOCROOT childa)
- Test: remap FK pozycyjny w `test-regression-0411-misc.sh`

## [v0.1.10]

- Fix: `disk --heavy` — `du -b` (bajty); wcześniej bloki 1K traktowane jak bajty → rozmiary ~1000× za małe
- Fix: `disk` / `disk --heavy` — `hm_status_clear` przed wypisaniem wyników (status nie dokleja się do pierwszej linii)
- Feat: `mysql heavy [--min-size X]` — bazy ≥ X oraz tabele ≥ X (domyślnie 1G; `information_schema`)
- UX: rozmiary wszędzie w formacie jak `mysql` (`6.44 GB` / `1.00 KB`) — `disk`, `size`, `redis`, `pm2` (`hm_human_size` / `hm_print_du_depth`)
- Feat: `health --ram` / `health --cpu` [`--count N`] — top procesów (RSS/%CPU) z mapowaniem domeny (`/home/…`), systemd service i cwd
- Feat: Tab — `supervisor start|stop|restart|logs <name>` uzupełnia nazwy workerów (oraz `all`)
- Feat: Tab — uzupełnianie nazw ze zbioru: MySQL DB, PM2, domeny (access/security/ols), Redis db/client, cron user
- Feat: `chrome` / detect — systemd `chrome-headless`, Puppeteer `~/.cache/puppeteer/chrome`, CDP `:9222` (+ `FORCE_CHROME_CDP`)
- Fix: `redis sites` — po skanie przywraca poprzedni kontekst REPL (`hm_clear_site_context` / `use`)
- Fix: `exit` / `quit` w kontekście `use <domena>` — powrót do `hmtools>` (nie wyjście z REPL)
- Fix: tymczasowy `hm_set_site_context` (redis/cron/security/backup/access/pm2/logs/ols/archive/restore) — `hm_site_context_push`/`pop` wraca do poprzedniego REPL
- Feat: `backup archive` — eksport kont MySQL 1:1 (`db-accounts.sql`: CREATE USER + GRANTS / hash) oraz konta Unix SSH (`unix-account.meta` + `unix-authorized_keys`)
- Feat: `backup restore` — odtwarza konto Unix (przed plikami) i konta MySQL (po imporcie baz), gdy są w snapshocie archive
- Feat: `backup` / `archive` — pliki z pełnego `$HOME` użytkownika strony (gdy obejmuje site root): `.ssh`, `.pm2`, `.config`, historia itd.; `site_root` w manifeście = faktycznie spakowany katalog
- Fix: `backup restore` — `chown` nie gubi grupy `public_html` (nogroup/lsadm); tar `--no-same-owner`; odrzucenie `--files-only`+`--db-only`; check miejsca na FS docelowym; escapowanie JSON w manifestach
- Feat/Sec: `backup full` — `db-accounts.sql`, `restore-full`; system-configs bez shadow/privkey; opcjonalne `BACKUP_ENCRYPT_PASSPHRASE`; flock; prune grace orphan; sha256 wrażliwych plików archive; child ze współdzielonym home → tylko docroot; umask w subshellu
- Fix/Sec: `BACKUP_ENCRYPT_PASSPHRASE` — `export` + fail-closed (bez plaintext przy błędzie openssl); `system-configs` wyklucza `privkey*.pem` i `ssh_host_*_key`; test `test-backup-encrypt-failclosed.sh`
- Fix: `backup restore-full` — flagi (`--system`) przed stampem; plan bez obietnicy rozpakowania sites/; archive anulowanie → rc≠0
- Fix: CyberPanel restore — INSERT bez jawnego `id` + mapowanie master_id/website_id; import fail → rc≠0
- Fix: restore bez unix-account.meta przy nieistniejącym userze — ostrzeżenie (root:root); archive dump DB childa mimo CP-skip „współdzielona”
- Fix: `system-configs` tar — `PIPESTATUS[0]` (nie rc gzip); `access ssh keys add` — duplikat po typ+blob (nie cała linia)
- Test: `scripts/test-regression-0411-misc.sh`
- Fix: `printf -- '-- …'` w archive/restore db-accounts (wcześniej `printf '--` → „invalid option”, brak HM_DROP_IF_MISSING w SQL)
- Fix: `archive`/`delete` `--force-nested` — kaskada childów (vhost/map/SSL/CP), user+cron+DB mastera exclusive; test `test-delete-child-nested.sh`
- Fix: `hm_backup_prefer_docroot_if_shared_home` — master (`…/public_html`) pakuje pełny HOME; zawężenie do docroot tylko dla child; test `test-backup-prefer-docroot-master.sh`
- Fix: `hm_find_site_by_arg` — brak cichego partial match; `backup restore`/`archive` używają dokładnej nazwy (`hm_find_site_by_arg_exact`)
- Fix: `backup archive` — przed exact-match zachowuje `domain_arg` (nieudane `domain="$(…)"` zerowało arg → partial na pustym stringu = Ambiguous wszystkich stron)
- Fix: `backup archive` db-accounts — `hm_mysql_exec_raw` (`-N -B -r`) dla SHOW CREATE USER/GRANTS (bez podwójnego `\\_` przy bazach z `_`)
- Fix: `backup archive` — nie stosuje `BACKUP_EXCLUDES` (pełny dump; opcjonalne `ARCHIVE_EXCLUDES`); site backup: kotwiczone `./tmp`/`./.git`/… + `excludes` w manifeście
- Fix: `backup archive`/`restore` — SSL bez `-h` (symlinki certbota); restore ssl/crontab/cyberpanel-site.sql; PM2 tylko hint; eksport `cyberpanel-site.sql`
- Fix: `backup archive` db-accounts — tylko exclusive (`HM_DEL_DB_USERS`); GRANT-y filtrowane do baz snapshotu; tag `HM_DROP_IF_MISSING`
- Fix: `backup restore` db-accounts — istniejący MySQL user → bez DROP/CREATE (zachowane hasło/obce GRANT-y); tylko GRANT-y z pliku
- Fix/Sec: `backup restore` db-accounts — dla istniejących kont usuwa `IDENTIFIED BY PASSWORD` / `IDENTIFIED WITH … AS` z GRANT (nie nadpisuje hasła); sam GRANT USAGE → skip; test `test-restore-db-accounts-identified.sh`
- Fix: `backup restore` — niepusta baza o tej samej nazwie → KOLIZJA / odmowa; świadome nadpisanie: `--overwrite-db`
- Fix/Sec: `backup restore` — istniejące konto Unix → odmowa (bez nadpisania hasła/kluczy/home); `--adopt-existing-user`; shared/protected → skip Unix + pliki do docroot; niepusty target → odmowa bez `--overwrite-files`
- Fix/Sec: `backup restore` child/shared — nie nadpisuje crontab współdzielonego usera (detekcja live bez unix-account.meta); archive nie eksportuje crona shared/protected; test `test-restore-shared-cron.sh`
- Fix: `backup archive` / `delete-site` — child/shared vhRoot → operacje na docroot (nie cały HOME mastera); cron/Unix pomijane przy shared; master z childami → odmowa / `--force-nested`; test `scripts/test-delete-child-nested.sh`
- Fix/Sec: `TMP_DIR` — domyślnie `/var/lib/hmtools/tmp`; `hm_ensure_secure_tmpdir` odrzuca symlink/cudzy owner/other-writable (1777) **bez chmod**; izolowany mktemp + EXIT cleanup; archive temp przez `hm_mktemp`; test `scripts/test-secure-tmpdir.sh`
- Fix: `hm_secure_tmpdir_fallback` ustawia `TMP_DIR` w miejscu (bez `$(…)` — wcześniej subshell gubił rejestr → wiele katalogów bez reuse/cleanup)
- Fix/Sec: `access` / `hm_del_user_is_protected` — UID < `UID_MIN` (login.defs, domyślnie 1000) chronione (daemon/messagebus); `ftp add` pokazuje faktyczny login CP (`blog_up1`); test `scripts/test-access-system-uid.sh`
- Fix/Sec: `security ban` (ufw) — nieskuteczny DENY za ALLOW usuwany przed `prepend`; bez fałszywego sukcesu przez nietrwały `iptables -I`; anulowanie planu → rc≠0; test `any-full-deny` w `test-ufw-deny-detect.sh`
- Fix: `redis flushdb N` — bez domyślnego `databases=16` przy zablokowanym CONFIG; odczyt z redis.conf; nieznane → probe SELECT / odmowa (nie FLUSHDB na db0); test `test-redis-flushdb-n.sh`

## [v0.1.9]

- Fix: `hm_ols_remove_domain_from_conf` — usuwa też `# hmtools restore — <domena>` (bez kumulacji po archive→restore)
- Fix: polszczyzna „1 dzień temu” (wiek indeksu apt/rpm; cert SSL) zamiast „1 dni temu”
- Feat: `access` — zarządzanie SSH (passwd/shell/keys) i FTP (CyberPanel/pure-pw) per strona (`HM_SITE_USER`)
- Fix: `backup site` / `backup full` — błąd mysqldump → `status: partial`, NIEKOMPLETNY, rc≠0 (nie cichy sukces)
- Fix: `security ban` / ufw — `prepend deny` (v4+v6), DETEKCJA tylko DENY/REJECT; rc≠0 przy całkowitej porażce
- Fix: `chrome version` — zachowanie rc timeoutu (124), bez `if ! …; then $?` (fałszywe rc=0)
- Feat: `redis` — detekcja, status/memory/dbs/clients/slowlog/sites, config/flush/restart/client kill
- Fix: zapis `httpd_config.conf` przez `cat >` (nie `mv` z mktemp 0600); bez narastających pustych linii przy archive/restore
- Fix: `security ban` — pełny ban ufw tylko przy DENY `Anywhere`/`Anywhere (v6)` (nie DENY na pojedynczy port)
- Fix: `access ftp` (pure-pw) — passwd/delete tylko dla kont należących do strony; `ftp add` respektuje ścieżkę w root
- Fix: `access … <domena>` — `hm_access_resolve_site` bez subshella `$(…)` (HM_SITE_*); `access status` → rc≠0 przy błędzie
- Fix: `access ssh keys` — odmowa symlinków `~/.ssh`/`authorized_keys` (bez zapisu/chown do plików poza home)
- Fix: `redis` — parse ERR/(error) przy config set / client kill; wartość ze spacjami; UX sites/clients/slowlog/restart/NOAUTH
- Fix: `redis flushdb N` — `redis-cli -n N FLUSHDB` (osobny SELECT nie zmienia DB; wcześniej czyściło db0)
- Fix: `redis flushdb N` — walidacja N vs `CONFIG GET databases` (+ limit długości) przed confirm; N≥databases nie czyści już db0
- Fix: `access ssh` — status bez „0\\n0” kluczy; `keys remove 0` → błąd; duplikat klucza przed confirm; CP FTP bez SQL plaintext hasła
- Fix: `access ssh keys` — anti-TOCTOU (recheck `-L`/path_ok po confirm; odczyt/zapis przez runuser); zakres #N przed planem; shell już włączony → skip
- Fix: `hm_run` / `hm_run_quiet` — redakcja `--password`/`--pass`/`-p` w logu RUN/RUN_END (FTP CyberPanel)
- Feat: `disk` — flagi `--drive` / `--inodes` / `--home`; `--heavy [--count N] [--deep N]` (domyślnie 3/5) — rekurencyjny top najcięższych od `/`
- Fix: `security ban` / ufw — pełny DENY liczy się tylko przed pierwszym ALLOW (v4/v6); DENY za ALLOW → prepend, nie fałszywe OK

## [v0.1.8]

- Refactor: `lib/pkg.sh` + `pkg/apt|rpm` — adapter menedżera pakietów; PHP/`update-php`/`ext` bez `case apt|dnf|yum`
- Refactor: `lib/os_family.sh` + `os/debian|rhel` — web group, apache, firewall; override per `OS_ID`
- Feat: `FORCE_PKG_MANAGER` w conf; docs `architecture-pkg.md` + reguła Cursor distro-adapters
- Feat: `php` — sekcja nowszych gałęzi LSPHP dostępnych w repo do instalacji (kanał stable/niepewna → `update-php`)
- Docs: `CHANGELOG.md` przeniesiony do `changelogs/CHANGELOG.md`
- Docs: `docs/FAQ.md` — FAQ z sekcjami toggle; pierwsze Q: mechanizm `update-php <ver>` (pełny przebieg krok po kroku)
- Refactor: komendy jako moduły `commands/<narzędzie>/` + loader `_load.sh`
- Refactor: logika toolowa `lib/backup/*` / `lib/sites/*` → `commands/backup|php|delete-site|_shared/sites/`
- Feat: pluginowy dispatch (`_dispatch.sh`) — aliasy / restricted / site bez centralnego `case`
- Docs: `structure.md` + `architecture-commands.md` (kontrakt rejestru modułów)
- Refactor: `help <polecenie>` — treści w `commands/*/main.sh` (`_hm_cmd_help` / `HM_CMD_HELP`); brak wpisu → „Brak podpowiedzi dla tego polecenia”
- Feat: detect — Supervisor + Chrome/Chromium (headless); `FORCE_SUPERVISOR` / `FORCE_CHROME_BIN`
- Feat: komendy `supervisor` (status/ctl/logs) i `chrome` (info/which/version/test headless); skrót w `health`
- Fix: `hm_detect_chrome` — bez `--version` na starcie (timeout 3s / leniwie); `/snap/bin/chromium`; trim wersji; 1× warn FORCE
- Fix: `help` / Tab z rejestru `HM_CMD_*` (w tym chrome/supervisor + podkomendy Tab)
- Fix: `supervisor` — logs = linie (nie bajty); `all` w kontekście = tylko strona + confirm; `FORCE_SUPERVISOR=no`; detect bez false-yes na samym conf; filtr user dokładny
- Fix: `security ban/unban` — dokładny match ufw; IPv6 (firewalld/ip6tables); ban we wszystkich jailach; walidacja IP; ostrzeżenie self-ban
- Fix: rpm candidate = dokładna nazwa pakietu; walidacja FORCE_*; komunikaty update-php / wiek indeksu
- Fix: `php` / php.net — `{"error":"Unknown version"}` nie cache’owane; kanał „brak danych” zamiast false-stable (`hm_php_parse_phpnet_json`)
- Fix: `webs delete` / archive — `virtualhost` case-insensitive w httpd_config; denylista `SITES_ROOT`; bez `pkill` na współdzielonym userze; inwentarz `--keep-db`; hardening `uninstall-hmtools`
- Fix: `backup restore` z archive — odtwarza ols-vhost-dir + snippet httpd_config/map; `webs archive` czyści niepełny snapshot na Drive (`hm_archive_purge_remote`)
- Fix: `backup full --yes` (cron); anulowanie bez TTY → rc≠0; walidacja stamp; niepełne snapshoty: purge/list BAD/prune; `backup site` rc≠0 przy błędzie plików
- Fix: polish `php` (kolumny ASCII, subpakiety w statusie, nieparsowalna wersja); `ols cache` bez global cachedata per-domena; walidacja nazwy proxy przed confirm
- Fix: `help`/`use` — kontekst z perms/htaccess/proxy/archive/supervisor; `logs` bez surowego `ls -la` przy braku plików
- Fix: `mysql dump-local` — walidacja ścieżki przed mkdir, umask 077; `mysql create` — hasło przez stdin (nie `-e`); install.sh `${DEST:?}`
- Fix: TSV `hm_resolve_site_paths` / `hm_dbs_for_site` — puste pola jako `-` (`hm_tsv_field`), bez zlewania kolumn przy `IFS=tab`; test `scripts/test-tsv-fields.sh`
- Fix: drobne UX/walidacja (retest v0.1.8) — chrome FORCE etykieta + timeout version; supervisor/cache/delete/restore cancel → rc≠0; detect FORCE warn 1×; IP (0.0.0.0, IPv6); port 99999; PHP `?` poza Nowsze; pkg OS_FAMILY przed apt-get; php.net negative-cache 10 min; cache flush bez podwójnego liczenia/„Uwaga”; webs `--keep-db` banner; restore bez pustego `/home` i bez duplikatu vhconf; list bez pustej tabeli; snapshot bez files* = BAD; mysql help `${TMP_DIR}/hmtools-db`; update-check tylko semver
- Fix: `security ban` / ufw — `ufw insert 1 deny from IP` (DENY przed ALLOW 22/80/443); komunikat gdy f2b OK a firewall nie
- Fix: `pm2 list` — puste pola TSV (script/porthint) jako `-` w jq; bez przesunięcia RST→PORT; ols/db hardening; test-tsv-fields
- Fix: `backup full` — błędy plików/konfig → status `partial` + rc≠0 (nie „zakończony”); restore OLS mapy per-listener (`# listener:`) bez dublowania
- Fix: `backup restore` — po ols-vhost-dir nie dokłada zbędnego `vhconf.conf` (używa istniejącego `vhost.conf` / `hm_vhost_conf_path`; standalone → `vhost.conf`)
- Fix: polish php — gramatyka wieku indeksu (`indeks z:` / `indeks:`); RPM candidate strip `.arch` z `dnf check-update`; `hm_run` przywraca stan `set -e`; `update-php` przeżywa refresh rc≠0; gałąź z `lsphpNN` przy ver=`?`
- Fix: `help` — lista kontekstu z przecinkami+spacjami (nie sklejona); tylko kanoniczne SITE (bez aliasów databases/log/perm); bez sekcji kontekstu w restricted; jedna stopka; `help` w kontekście ma `supervisor`; blurb z opisu nie z linii użycia

## [v0.1.7]

- `webs`: pod listą — suma rozmiarów wszystkich serwisów (kolumna SIZE)
- Docs: README → `docs/*.md` (install, commands, backup, …) + linki w README
- Fix: `hmtools -c "cmd args"` — rozbijanie zacytowanej komendy (cron `backup`/`prune`)
- Fix: `PIPESTATUS` — snapshot tablicy po potoku (`mysqldump`/`tar`; `set -u`)
- Fix: `backup restore` — bez podwójnego `gunzip`; walidacja nazw baz (`hm_is_valid_db_name`)
- Fix: `ols cache flush` — pusta lista LSCache; whitelist `/var/www`; `proxy set-port [domena]`
- Fix: `mysql dump --local <katalog>` — zapis `${db}-stamp.sql.gz` w podanym katalogu
- Fix: `php` — puste pola TSV (`cand_clean`/`branch`) nie zlewają kolumn przy `IFS=tab`
- Fix: `webs archive` — stdout trybu plików (`>&2`); puste `archive_dbs` bez fałszywej iteracji
- Fix: `webs delete` — puste tablice bez `[@]:-`; whitelist `SITES_ROOT`
- Feat: `detect` — karta stosu (OS/panel/WWW/DB), hinty narzędzi, `FORCE_*` w conf
- Feat: wsparcie OS (Ubuntu/Debian/Alma/Rocky/CentOS) + tryb restricted → `uninstall-hmtools`
- Docs: `docs/tested/` — checklisty testów ręcznych per OS (checkboxy)

## [v0.1.6]

- Docs: README — mapa komend (`ols`/`mysql`/`pm2`/`security`/`backup`/`perms`), restore, troubleshooting
- UX: `hm_progress_bar` / `hm_status_line` na TTY (fd 3 przy tee logów) — bez śmieci w logach
- UX: `hm_run` — spinner + czas + ostatnia linia podczas apt/acme/certbot/…
- UX: postęp w `webs`/`php`/`info`/`size`/`clean`/`perms`/`disk`/`ssl`/`health`/`mysql`/`backup`/`security`/`logs`/`pm2`
- `php`: Candidate z `apt-cache`/`dnf` (nie php.net); flagi `--refresh` / `--phpnet`; `update-php` spójny z repo
- UX: `hm_confirm_plan` / `hm_confirm_plan_critical` — plan kroków + wpisanie `yes` przed ciężkimi operacjami
- `webs delete` / `delete-site` — całkowite usunięcie serwisu (inwentaryzacja + plan critical)
- `webs archive` / `backup archive` — Drive + Atomic Guard + usunięcie; `prune` chroni `type=archive`

## [v0.1.5]

- Fix: `pm2` w kontekście `use` — bin/PM2_HOME ze strony (nie cudzy nvm z `/home/*`)
- Fix: Tab przy wielu dopasowaniach nie wywala hmtools (`set -e` + `bind -x`)
- `php`: porównanie zainstalowanych LSPHP z najnowszymi wersjami z php.net
- `update-php` / `php update <ver>` — aktualizacja `lsphp*` z potwierdzeniem + reload OLS
- `ssl`: wyraźny czerwony alert przy wygasłym certyfikacie
- `renew-ssl` / `ssl renew` — odnowienie Let's Encrypt (cyberpanel / acme / certbot)
- Fix: `dbs` w kontekście strony — poprawny schemat CyberPanel + heurystyki
- `dbs` globalnie: sortowanie malejąco po rozmiarze
- `clean`: szczegółowy podgląd (ścieżki/rozmiary/zawartość) + potwierdzenie yes/no
- `size` (kontekst strony): dodatkowy poziom — top w `public_html` / dużych katalogach
- `backup config`: katalog root na Drive; struktura `full/` + `<domena>/`
- Logi: pełny capture stdout/stderr sesji, `CMD_END`, `hm_run`, `CONFIRM`
- Fix: crash `local` poza funkcją w `bin/hmtools` (oneshot + REPL)
- Fix: unbound `$1` przy `use` / `mysql dump` / `cron user` bez argumentu (`set -u`)
- `backup list [domena|full]` — snapshoty + manifest z Drive
- `backup restore` — odtwarzanie `files.tar.gz` / `files.chunks` + baz (+ vhost/chown/ols)
- `backup prune [--days N] [--dry-run] [--yes]` + `BACKUP_KEEP_DAYS` / `BACKUP_KEEP_MIN`
- `backup schedule [enable|disable|status]` → `/etc/cron.d/hmtools-backup`
- Refactor: `lib/backup.sh` → `lib/backup/{core,list,restore,prune,schedule}.sh`
- Refactor: `lib/sites.sh` → `lib/sites/{vhost,ssl,discover,print,php}.sh`
- Refactor: `lib/common.sh` → `lib/common/{ui,config,context,self}.sh`
- Refactor: `lib/complete.sh` → `lib/complete/{helpers,tab}.sh`
- `php set <ver>` — przełączanie LSPHP strony (vhost / CyberPanel + reload)
- `php ext` / `php ext install` — moduły `php -m` + instalacja `lsphpXX-*`
- `php ini` / `php ini set` — limity `php.ini` + nadpisania vhost / `.user.ini`
- `php restart` / `php ps` — kill workerów Detached Mode + podgląd procesów
- Refactor: `setup-rclone` → `hm_rclone_save_remote_conf` (bez `.bak`)
- Refactor: wspólny `hm_ols_reload_soft` (`detect`) w `ols` / `ssl` / health / php
- Refactor: health SSL przez `hm_ssl_status` / `hm_ssl_days_left`
- Fix: martwe warunki vhroot/docroot; `clean` → `hm_confirm`; ssl acme/certbot → `hm_run`
- CI: `.github/workflows/lint.yml` (`bash -n` + shellcheck)
- Fix: REPL/`-c` — bez rozwijania globów (`set -f`, `"$@"`) przy `?` / `*`
- Fix: log capture — TTY fd 3/4, detach przy prompcie; `hm_run_on_tty` dla `cron edit` / `rclone config`
- Fix: `hm_discover_sites` zawsze skanuje vhosty OLS (także przy CyberPanelu)
- Fix: `hm_ssl_paths_for_domain` — `certFile` + `$VH_ROOT` / `$SERVER_ROOT`
- Fix: `renew-ssl` poza `use` — webroot z `hm_resolve_site_paths`
- Fix: Tab w kontekście strony podpowiada `info` / `size` / `logs` / `clean` / `back`
- CI: lint — tylko `workflow_dispatch` + `if: false` (zero uruchomień przy push/PR)
- Security: walidacja nazw DB / domen przed SQL i `mysqldump`
- Security: walidacja `RCLONE_REMOTE` przed zapisem do `hmtools.conf`
- Security: `pm2` tylko systemowy bin + `runuser` na właścicielu `PM2_HOME`
- Security: `clean` — bez symlinków poza katalogiem strony
- Security: `LOG_DIR` / `TMP_DIR` `0700`, pliki logów `0600`
- Fix: tar kod 1 (file changed) nie przerywa `backup site`/`full`; stderr widoczny
- Fix: `mysqldump` → lokalny tmp, potem upload (bez pustych `.sql.gz` na Drive)
- Fix: brak duplikatu `/etc/crontab` w backup system configs
- `ols stats` / `top` — live `.rtreport` (RPS, vhosty, WAITQUE LSAPI)
- `ols htaccess` / `htaccess enable` — `autoLoadHtaccess` + mtime vs OLS
- `ols cache status|flush` + `clean --lscache`
- `ols proxy` / `proxy set-port` — zdrowie backendów reverse proxy
- `ols admin status|pass` — port WebAdmin, tunel SSH, `admpass.sh`
- `mysql`: `dump --local` / `dump-local`, `import`, `cli`, `top`, `optimize`, `create`
- `pm2`: `restart`/`reload`/`stop`/`start`/`logs`/`save` jako właściciel `PM2_HOME`
- `perms [check|fix]` — uprawnienia OLS/CyberPanel (`docroot` nogroup `750`)
- `logs`: `stderr.log` OLS, `errors`, `stats`/`top` (HTTP/IP/URL), `follow`
- `security`: `ports`, `status`, `ssh`, `fail2ban`/`ban`/`unban`, `scan` docroot
- `health`: skrócone ostrzeżenia o publicznych portach wrażliwych

---

## [v0.1.4] — 2026-10-27

### Instalacja tej wersji

```bash
curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash

HMTOOLS_VERSION=v0.1.4 curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash
```

### Zmiany

- Fix: prompt `hmtools>` / `[domena]>` nie znika przy pisaniu / Tab
- Prompt w `read -e -p` (readline); Tab bez zbędnego outputu
- Wczesny cache domen; lista kandydatów dopiero przy 2. Tab (gdy brak postępu)
- Ekran powitalny: żółte powiadomienie o nowszej wersji + komenda curl|bash
- `pm2`: czytelniejsza tabela, sortowanie po porcie ↑, skan PM2_HOME użytkowników
- Fix: resolucja `$VH_ROOT` / usera strony (`cron` w `use`, info, ścieżki)
- `cron` w kontekście: skan crontabów użytkowników; kompletna lista komend po `use`

---

## [v0.1.3] — 2026-10-27

### Instalacja tej wersji

```bash
# najnowsza (gdy v0.1.3 jest aktualnym tagiem) — bez HMTOOLS_VERSION
curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash

# na sztywno v0.1.3
HMTOOLS_VERSION=v0.1.3 curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash
```

### Zmiany

- Fix: `pm2.sh` — błąd składni `[[ =~ ]]` (klasa `[= ]`) blokujący start hmtools

---

## [v0.1.2] — 2026-10-27

### Instalacja tej wersji

```bash
# najnowsza (gdy v0.1.2 jest aktualnym tagiem) — bez HMTOOLS_VERSION
curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash

# na sztywno v0.1.2
HMTOOLS_VERSION=v0.1.2 curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash
```

### Zmiany

- Tab-complete w REPL: `use <domena>` (oraz komendy / `backup` / `ols`)
- Dopasowanie domen także po zamianie `-`/`_` na kropki
- `help <polecenie>` — szczegółowa pomoc do konkretnej komendy
- `cron` / `crons` — lista i edycja CRON (system, users, kontekst strony)
- `pm2` / `node` / `apps` — procesy PM2/Node (porty, status, proxy OLS, filtr strony)

---

## [v0.1.1] — 2026-10-27

### Instalacja tej wersji

```bash
HMTOOLS_VERSION=v0.1.1 curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash
```

### Zmiany

- Stabilniejsza instalacja `curl | bash` (kopiowanie przez `/bin/cp`, bez `rsync`)
- Poprawne rozpakowywanie archiwum z GitHuba (bez `find|head` / `pipefail`)
- Obsługa skryptów bez bitu `+x` w repozytorium (`chmod` po extract)
- Fallback do brancha `develop`, gdy tarball taga się nie uda
- Symlink komendy w `/usr/bin/hmtools` (oraz `/usr/local/bin`) — działa gdy `/usr/local/bin` nie jest w `PATH`
- [`.gitattributes`](.gitattributes) — LF dla skryptów
- Czytelniejsze logi postępu instalacji (stderr)

---

## [v0.1.0] — 2026-10-27

### Instalacja tej wersji

```bash
HMTOOLS_VERSION=v0.1.0 curl -fsSL https://raw.githubusercontent.com/hubert-m/vps-ssh-tools/develop/install.sh | bash
```

### Zmiany

- Interaktywny shell kontekstowy (`webs` → `use` → `exit`)
- Auto-detekcja CyberPanel / OpenLiteSpeed / MariaDB–MySQL
- Lista i szczegóły stron (`info`, `size`, `dbs`, `ssl`, `php`, `logs`)
- Backupy streamingowe na Google Drive (rclone) — strona i cały serwer
- Oszczędność dysku: stream + chunki, próg wolnego miejsca
- Narzędzia: `disk`, `ols`, `ssl`, `mysql`, `health`, `clean`, `detect`
- Instalacja/aktualizacja jednym `curl | bash` (porównanie po git tagach)
- Logi pracy w `/hm-tools/logs` (`applog`)
- Komendy: `update-hmtools`, `version` (+ wypis changelogu)
- Powitanie po pierwszej instalacji
- Odinstalowanie: `uninstall-hmtools [--yes]`

---

[Unreleased]: https://github.com/hubert-m/vps-ssh-tools/compare/v1.0.1...HEAD
[v1.0.1]: https://github.com/hubert-m/vps-ssh-tools/compare/v1.0.0...v1.0.1
[v1.0.0]: https://github.com/hubert-m/vps-ssh-tools/compare/v0.1.15...v1.0.0
[v0.1.15]: https://github.com/hubert-m/vps-ssh-tools/compare/v0.1.14...v0.1.15
[v0.1.2]: https://github.com/hubert-m/vps-ssh-tools/releases/tag/v0.1.2
[v0.1.1]: https://github.com/hubert-m/vps-ssh-tools/releases/tag/v0.1.1
[v0.1.0]: https://github.com/hubert-m/vps-ssh-tools/releases/tag/v0.1.0
