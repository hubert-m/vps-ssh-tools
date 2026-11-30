# Mapa komend

## Globalne (`hmtools>`)

| Komenda | Opis |
|---------|------|
| `webs [--quick] [--suspended]` | Lista usług webowych (STATUS; filtr suspended) |
| `webs delete <d>` / `delete-site` | Całkowite usunięcie serwisu (`yes` + nazwa domeny) |
| `webs archive <d>` / `backup archive` | Archiwum Drive → verify → usunięcie z VPS |
| `site create <d> --php <ver> […]` / `site-create` / `create-site` | Nowa strona (CyberPanel CLI lub OLS); `--ssl`/`--dkim`/`--no-open-basedir` |
| `site new <d> --db mysql\|postgres\|sqlite [--redis] [--yes]` | Baza + `shared/.env` (0600); hasło tylko na TTY |
| `site new <d> --runtime node --node 24,22 --process pm2\|systemd` | nvm z tagu i SHA-256, corepack, port tylko na 127.0.0.1 |
| `site new <d> --php 8.4 --php-preset laravel` | FPM per serwis, repo PHP dopiero po zgodzie, Composer ze SHA-384 |
| `site new <d> --webserver nginx\|apache\|ols --proxy-port auto` | Vhost z szablonu, port tylko na 127.0.0.1, reload po walidacji |
| `site new <d> --preset laravel\|next\|static` | Preflight, user, katalogi `shared/logs/releases`, alias `www` |
| `site new <d> --from profil.json` / `--resume` / `--rollback` | Manifest 0600 bez haseł, journal z cofaniem, drugie uruchomienie pomija istniejące kroki |
| `site manifest <d>` / `site show <d> [--json]` | Podgląd manifestu; `--json` maskuje hasła |
| `site runtime php\|node\|python\|dotnet <ver>` | Zmiana wersji; błąd zostawia poprzednią. Wspólne runtime zostają |
| `site doctor <d>` | Dryf: brak unitu, inny port, vhost bez domeny |
| `site new <d> --cron laravel --worker queue --workers 2 --health-path /up [--open-port N]` | Timer, worker, logrotate; port aplikacji zostaje na 127.0.0.1 |
| `site new` / `new-site` / `site new <d> --dry-run [--json]` | Kreator albo sam plan; `--json` to jeden obiekt, bez zmian na dysku |
| `openvpn` / `openvpn status` | Skrót stanu, albo podpowiedź `install --dry-run` gdy brak instalacji |
| `openvpn doctor` | Pakiety, unit i tryb kluczy (oczekiwane 0600) |
| `openvpn audit` / `fail2ban` / `ca rotate` | Audyt tylko do odczytu, jail Fail2Ban, rotacja CA z bundlem |
| `openvpn config show\|set` | Klucze stanu ENDPOINT, PORT, PROTO, DNS, SUBNET |
| `openvpn install --yes` / `--dry-run` | PKI, `hm.conf` z tls-crypt i AES-256-GCM, NAT bez ruszania SSH |
| `openvpn backup --local` / `restore` | Archiwum z manifestem SHA-256, lokalnie 0600, zdalnie tylko zaszyfrowane |
| `report weekly [--send] [--json] [--html]` | Tygodniowy raport; brak sekcji jest pominięty, webhook dostaje JSON |
| `openvpn client add\|export\|list\|show` | Profil `.ovpn` inline (0600), tabela klientów, sekret tylko na TTY |
| `openvpn client revoke\|renew` / `openvpn crl update` / `openvpn check --notify` | Unieważnienie, CRL 0644, cron i alarm z deduplikacją |
| `site env list\|set\|unset\|show` | Sekrety serwisu, wartości na liście zamaskowane |
| `site create <child> --child-of <master> --php <ver>` | Child domain (`--path`, `--ssl`) |
| `clone <a> <b>` | Kopia strony (pliki+DB); staging.* → noindex; `--basic-auth` i `--secret-file` |
| `mail …` | Skrzynki CP (`add`/`passwd`/`delete`/`forward`/`catchall`) + diag (`queue`/`log`/`check`/`dkim`/`blacklist`) |
| `dns` / `dns check <d>` | Strefy PowerDNS + diagnostyka A/AAAA/MX/SPF/DKIM/DMARC/CAA vs IP VPS |
| `dns expiry` / `drift` / `dnssec` | Wygaśnięcie (RDAP, cache 24 h), diff rekordów i stan DNSSEC |
| `wp sites` / `wp install <d> …` | Lista instalacji WP; opcjonalnie `cyberpanel installWordPress` |
| `wp cli-info` / `wp cli-update` | Info bundled WP-CLI; `cli-update` podmienia `lib/wp-cli/wp-cli.phar` (SHA-512). Instalator hmtools pobiera phar tylko, gdy pliku nie ma |
| `use <n\|domena>` | Wejście w kontekst (Tab uzupełnia domenę z listy) |
| `backup setup` | Instalacja/konfiguracja rclone + Google Drive |
| `backup config` | Ustaw katalog root backupów na Drive (jednorazowo) |
| `backup show` / `targets` | Root + lista celów; `target add s3\|b2\|sftp\|local` |
| `backup full [--targets a,b]` | Pełna kopia (+ replikacja na kolejne cele) |
| `backup site <d> [--target n]` | Kopia strony (multi-cel) |
| `backup local <d> [--keep N]` | Szybka kopia lokalna (`BACKUP_LOCAL_ROOT`) |
| `backup inc …` | restic (init/site/list/restore/forget); hasło w `restic.pass` |
| `backup list [domena\|full]` | Snapshoty + manifest |
| `backup restore … [--target n]` | Odtwórz pliki/DB (rclone lub lokalnie) |
| `backup verify …` | Próbny restore (katalog 0700, baza `hmtools_verify_*`, cron tygodniowy); nie rusza żywej strony |
| `backup prune` / `schedule` | Retencja snapshotów / cron `/etc/cron.d/hmtools-backup` |
| `backup test` | Test połączenia rclone / lokalnego root |
| `update check` | Przegląd: pakiety / security / OLS / CyberPanel / reboot-required |
| `vuln` [`os`\|`wp`\|`eol`] [`--json`] | CVE pakietów, wtyczki/motywy WP, EOL (PHP, Node, OLS, MariaDB, OS). Token API tylko z env albo pliku 0600 |
| `integrity wp` [`--all`\|domena] | Checksumy core i wtyczek WP jako user strony |
| `integrity baseline` / `check` / `schedule` | Baseline sha256 plików systemowych, diff (`--json`, `--notify`) i cron |
| `update security\|packages\|ols\|cyberpanel` | Aktualizacje z potwierdzeniem; kopia przed CP; weryfikacja usług |
| `update auto-security on\|off` | unattended-upgrades / dnf-automatic |
| `update-hmtools [--force]` | Update z GitHuba + wypis „co nowego” |
| `version` | Wersja lokalna/remote + changelog tej wersji |
| `uninstall-hmtools [--yes]` | Usuwa `/hm-tools` i symlink (z potwierdzeniem) |
| `applog [N]` | Ostatnie N linii logu hmtools (domyślnie 50) |
| `history [N]` / `history -c` / `history -d N` | Ostatnie polecenia hmtools, numerowane jak `history` w bashu (domyślnie 50; `HISTORY_LIMIT`) |
| `disk` [`--drive`] [`--inodes`] [`--home`] [`--heavy` [`--count N`] [`--deep N`] [`-p ŚCIEŻKA`]] | `df` / inody / top `/home`; `--heavy` — rekurencyjnie najcięższe pliki/katalogi od `/` albo od `-p` (domyślnie count=3, deep=5) |
| `ols …` | OLS: `status`/`reload`/`restart`/`log`, `stats`/`top`, `htaccess`, `cache`, `proxy`, `admin`, `vhost` |
| `ssl` | Certyfikaty SSL (status / dni; WYGASŁ i SELF-SIGNED na czerwono) |
| `ssl issue [domena]` | Pierwsze wystawienie LE albo zamiana self-signed (HTTP-01 + pre-check; `--with-www` / `--aliases`; `--wildcard --dns pdns\|cloudflare`) |
| `ssl renew [domena]` | Odnowienie istniejącego LE (cyberpanel → acme.sh → certbot); alias: `renew-ssl` |
| `ssl diagnose [domena]` | Ostatni błąd ACME → czytelna przyczyna |
| `ssl hostname` / `ssl mail` | Hostname panelu / poczta (mailServerSSL) |
| `ssl acme-update [--yes]` | Odśwież klienta acme.sh i ustaw domyślne CA na Let's Encrypt |
| `mysql` / `dbs` | Lista baz; `heavy [--min-size X]` (bazy/tabele ≥ X, domyślnie 1G); `dump`/`dump-local`/`import`/`cli`/`top`/`optimize`/`create` |
| `cron` / `crons` | Crony systemowe / users / strony; `cron edit`; `cron monitor` i `cron-run` |
| `config track` / `log` / `diff` / `rollback` | Lokalne repo konfiguracji, bez sekretów i bez pusha |
| `pm2` / `apps` | PM2: lista, proxy, `restart`/`reload`/`logs`/`save` |
| `node` | Serwisy z `.nvm` / `.npm` (obok `public_html`): wersje nvm i npm vs najnowsze; `node update nvm\|npm` |
| `php` | LSPHP: lista vs repo + nowsze gałęzie do instalacji (`--refresh` / `--phpnet`), `set`/`ext`/`ini`/`restart`/`ps` |
| `update-php <ver>` | Aktualizacja / instalacja LSPHP (np. `8.4`, `8.6`) z potwierdzeniem |
| `health` [`--ram`] [`--cpu`] [`--count N`] [`--live`] [`--interval N`] | Przegląd; top RAM/CPU; `--live` (min. 2 s, q/Ctrl+C) |
| `stats` [`day\|week\|month`] | Historia CPU/RAM/swap/load/IO/sieć/dysk; `collect`, `top`, `at` |
| `monitor http` | Uptime stron (kod, czas, keyword, TLS, pętla przekierowań) i alert `notify` |
| `health --check` / `health watch` | Alert dysk/SSL/usługi (+ `--notify`); cron co 15 min |
| `notify …` | Powiadomienia e-mail/webhook (`setup`/`test`/`status`); dedup 24h |
| `services …` | Status/restart/enable usług stosu (lsws, MariaDB, Postfix, …); failed na czerwono |
| `logs system …` | Logi mail/ftp/auth/cyberpanel/modsec/lsws/mysql (`--grep`/`--follow`/`--since`); `logs clean` |
| `limits …` | Zużycie/limity per strona (cgroup CPU/RAM/IO, quota dysku); `check`/`set`/`clear` |
| `firewall …` | Porty/reguły (ufw/firewalld/CSF): `allow`/`deny`/`remove`/`whitelist` |
| `security …` | Audyt: `ports`, `ssh` (+ `set`/`confirm`), `audit` (wynik 0–100), `events`, Fail2Ban `ban`/`unban`, `scan`, `malware`, `waf` |
| `access …` | SSH/FTP strony: `ssh` (passwd/shell/keys), `ftp` (list/add/passwd/delete) |
| `redis …` | Redis: status/memory/dbs/clients/slowlog/sites; `config`/`flush*`/`restart`/`client kill` |
| `docker …` | Kontenery: lista (+ domena OLS proxy), logs, start/stop/restart, compose ls/pull/up, prune (domyślnie dry-run) |
| `chrome …` | Headless: info/wersja/test, karty CDP (`tabs`/`open`/`tab close`), `disk`/`clean` (dry-run), `ps`/`restart`/`log`. Binarka z katalogu użytkownika nie jest uruchamiana jako root |
| `git` / `deploy` | (w `use`) status/attach/klucz deploy; deploy pull+build+reload / rollback |
| `detect` | Wypisz wykryty panel / webserver / DB |
| `help [polecenie]` | Lista komend lub pomoc do wybranej (np. `help use`) |
| `exit` | Na głównej: wyjście z hmtools; w `[domena]>`: powrót do `hmtools>` |

## JSON i metryki

`--json` drukuje jeden obiekt na stdout, bez kolorów i bez komunikatów UI. Błąd idzie na stderr i zwraca kod różny od zera. Klucze są stałe.

| Komenda | Klucze |
|---------|--------|
| `webs --json` | `sites[]`: `domain`, `php`, `ssl`, `size_bytes`, `status` |
| `wp sites --json` | `sites[]`: `domain`, `version`, `plugins`, `themes`, `maintenance`, `php` |
| `ssl --json` | `certs[]`: `domain`, `status`, `days`, `expiry` |
| `services --json` | `services[]`: `name`, `unit`, `active`, `enabled` |
| `backup list --json` | `snapshots[]`: `scope`, `stamp`, `age_seconds`, `ok` |
| `backup targets --json` | `targets[]`: `name`, `kind`, `spec`, `default` |
| `security status --json` | `firewall`, `fail2ban`, `bans`, `updates_pending` (`-1` = brak liczby) |
| `security ports --json` | `ports[]`: `port`, `proto`, `address`, `process` |
| `node --json` | `sites[]`: `domain`, `nvm`, `npm` |
| `docker --json` | `containers[]`: `name`, `image`, `status`, `ports` |
| `limits --json` | `sites[]`: `domain`, `user`, `disk_bytes`, `cpu`, `mem`, `io` |
| `disk --json` | `filesystems[]`: `mount`, `used_percent`, `avail_kb`, `fstype` |
| `mysql --json` | `databases[]`: `name`, `size_bytes` |
| `metrics export [--textfile ŚCIEŻKA]` | Atomowy zapis `.prom` (tmp + mv). Domyślnie `/var/lib/node_exporter/textfile/hmtools.prom` |
| `metrics timer [--yes]` | Cron co 15 min. Wiek kopii liczy lokalne stemple w `BACKUP_LOCAL_ROOT`. Uptime HTTP jest w pliku, gdy działa `monitor http` |

Serie: `hmtools_backup_age_seconds`, `hmtools_cert_days_left`, `hmtools_service_up`, `hmtools_http_up`, `hmtools_fail2ban_bans`, `hmtools_security_updates_pending`.

## Dashboard

| Komenda | Opis |
|---------|------|
| `dashboard build [--out KATALOG]` | Statyczny `index.html` z danych `--json` (health, domeny, certy, usługi, kopie, uptime, aktualizacje, audyt). Tekst jest escapowany |
| `dashboard serve [--port 8765] [--python] [--dry-run]` | Plan nasłuchu tylko na `127.0.0.1` albo `::1`. `--python` to `http.server --bind`. Inny adres jest odrzucany |
| `dashboard schedule enable\|disable [--yes]` | Cron przebudowy HTML |
| `dashboard publish --domain D --allow IP --yes` | Opcjonalny vhost. Hasło basic auth zostaje w pliku auth, poza HTML |

## W kontekście strony (`[domena]>`)

| Komenda | Opis |
|---------|------|
| `info` | Pełne info: ścieżki, rozmiar, DB, SSL, PHP |
| `size` | Rozmiary katalogów + top `du` |
| `dbs` | Bazy (CyberPanel confirmed + heurystyka); też `dbs cli` itd. |
| `ssl` | Certyfikat; WYGASŁ / SELF-SIGNED → czerwony alert |
| `ssl issue` / `ssl renew` / `ssl diagnose [domena]` | Wydanie LE / odnowienie / diagnostyka ACME |
| `ssl acme-update` | Odświeżenie klienta acme.sh |
| `renew-ssl` | Alias → `ssl renew` |
| `php` | `set` / `ext` / `ini` / `restart` / `ps` — `php help` |
| `logs [N\|errors\|stats\|follow]` | Logi vhosta + OLS `stderr.log`; analityka / live |
| `logs system …` / `logs clean …` | Logi systemowe (jak globalnie) |
| `cron` | Crony użytkownika strony (+ heurystyka w `/etc`) |
| `pm2` | Procesy strony; `restart`/`reload`/`logs` jako user strony |
| `node` | nvm/npm tego serwisu (`.nvm`/`.npm`); `node update nvm\|npm` |
| `limits …` | Limity CPU/RAM/IO (slice) / dysk (quota); `set`/`clear`/`check` |
| `suspend` / `unsuspend` | Zawieszenie 503 (+ maintenance/`--allow-ip`); odwieszenie |
| `openbasedir status\|on\|off` | `php_admin_value open_basedir` w vhconf (blok hmtools) |
| `alias list\|add\|remove` | Aliasy (parked) — mapa OLS / CyberPanel `createAlias` |
| `child list` | Domeny podrzędne mastera |
| `wp` / `wp update` / `wp plugins` / … | WP-CLI jako user strony; snapshot przed update; `search-replace` dry-run; `rollback` |
| `malware scan\|report\|quarantine\|restore` | Skan sygnaturowy (ClamAV/Imunify/maldet), kwarantanna 0700, restore 1:1 |
| `waf` / `waf whitelist <id> [--uri]` | ModSecurity per strona: blokady z audit logu; SecRuleRemoveById (# hmtools:waf) |
| `clone <cel>` / `staging` / `deploy <prod>` | Klon pliki+DB (staging.*), noindex/basic-auth; deploy ze snapshotem + rollback |
| `mail` / `mail add\|passwd\|delete\|forward\|catchall` | Skrzynki domeny (CyberPanel CLI); przekierowania/catch-all (DB+reload) |
| `dns` / `dns list\|add\|edit\|delete\|export` | Rekordy strefy PowerDNS (CyberPanel CLI + SOA); `dns check` też globalnie |
| `git` / `deploy` | Status repo, klucz deploy, attach, pull+build+reload, rollback |
| `backup` | Pełna kopia środowiska (pliki + DB) → Drive |
| `clean [--lscache]` | Podgląd cache/tmp (+ LSCache) → potwierdzenie |
| `vhost show\|edit\|rollback` | Podgląd/edycja vhconf (diff, bak.hmtools.\<stamp\>, reload, rollback) |
| `rewrite preset …` | Presety HTTPS / www / non-www / SPA (`# hmtools:…`) |
| `headers preset security [--hsts]` | Nagłówki bezpieczeństwa (XFO, XCTO, RP, opcjonalnie HSTS) |
| `cache settings [--ttl N] [--exclude PATH]` | LSCache w vhconf (TTL / exclude) |
| `htaccess [enable]` | Diagnostyka `.htaccess` / `autoLoadHtaccess` |
| `proxy [set-port N]` | Zdrowie reverse proxy OLS / zmiana portu |
| `perms [check\|fix]` | Uprawnienia pod OLS/CyberPanel (`nogroup` 750) |
| `delete-site […]` | Usuń bieżącą stronę (inwentaryzacja + plan critical) |
| `archive` | Archiwum Drive → verify → usunięcie tej strony |
| `access …` | SSH/FTP bieżącej strony (`status` / `ssh` / `ftp`) |
| `redis …` | Status/memory/sites (filtr domeny); mutacje jak globalnie |
| `docker …` | Kontenery powiązane z portami proxy tej strony |
| `exit` | Wyjście z kontekstu |

## Cloudflare

```text
hmtools> cf setup
hmtools> cf realip apply
hmtools> cf purge example.com --all
hmtools> cf attack on example.com
hmtools> cf status example.com
```

Token jest czytany ze stdin i ląduje w pliku 0600. Lista zakresów Cloudflare odrzuca `0.0.0.0/0`. Purge po deployu włącza `HM_CF_PURGE_ON_DEPLOY=1`.

## Traffic

```text
hmtools> traffic day
hmtools> traffic sites --since 24h
hmtools> traffic now
hmtools> traffic spikes
```

Log access jest czytany strumieniowo. Pole `cf=` jest adresem klienta za Cloudflare. Skok podpowiada `security ban`.

## Memory

```text
hmtools> memory oom --since 7d
hmtools> memory swap create 1G
hmtools> memory zram on
hmtools> memory sysctl profile apply web-small
hmtools> memory sysctl profile rollback
```

OOM mapuje cgroup albo nazwę procesu na stronę. Swap i zram odmawiają na OpenVZ i LXC. Profil sysctl ma kopię i rollback.

## Docker

```text
hmtools> docker                 # lista + OLS proxy domain
hmtools> docker logs n8n 100
hmtools> docker compose ls
hmtools> docker df                 # docker system df (nic nie usuwa)
hmtools> docker df --verbose
hmtools> docker prune --dry-run   # podgląd system prune
hmtools> docker prune --all --execute   # system prune -a; wolumeny tylko z --volumes
hmtools> docker compose update n8n
hmtools> docker scan nginx:1.25
hmtools> docker audit
[app.example.pl]> docker        # filtr pod proxy strony
```

## PM2 / Node / Next

Dla aplikacji React/Node/Next uruchamianych przez PM2 (często za reverse-proxy OLS na różnych portach):

```text
hmtools> pm2              # wszystkie procesy + mapa proxy OLS → port
hmtools> pm2 ports        # nasłuchujące porty node/pm2/next (ss)
hmtools> pm2 site app.pl  # procesy powiązane ze stroną
hmtools> use app.pl
[app.pl]> pm2             # filtr: cwd / nazwa / port proxy
[app.pl]> pm2 restart all # runuser + PM2_HOME użytkownika strony
[app.pl]> pm2 logs 100
```

Alias: `apps`. Wersje nvm/npm: `node` (`help node`). Pomoc procesów: `help pm2`.

← [README](../README.md) · [Szybki start](quickstart.md)
