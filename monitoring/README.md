# E1 - OpenNMS monitoring (Tested)

```bash
cd monitoring
bash make-env.sh                         # random passwords into .env (never commit it)
set -a && source .env && set +a
docker compose up -d --build
docker compose ps | tee ../evidence/E1-01_compose.txt     # screenshot too: E1-01
```
Open http://localhost:8980/opennms, sign in admin/admin, change the password when prompted (E1-02 is the curl check: admin/admin 401, new password 200).

Syslog: the container rebuilds service-configuration.xml from environment variables at every start, so editing the XML
does not survive a restart (first attempt, evidence/E1-12). Syslogd is switched on by CORE_SERVICE_SYSLOGD_ENABLED: "true"
in docker-compose.yml; E1-12 also shows UDP 10514 listening after the fix.

SNMPv3 checks (E1-03) and OpenNMS set-up through the REST API (E1-04): SNMPv3 credentials for 10.99.0.22 and the
requisition in requisition-NEL-PoC.xml, then import and wait for both nodes:
```bash
bash e1_setup.sh     # asks for your OpenNMS admin password (nothing shows as you type)
```

Timed outage tests (they prompt you when to screenshot):
```bash
# both ask for your OpenNMS admin password (nothing shows as you type)
python e1_outage_test.py service --runs 3     # T1-T3, about 30 min
python e1_outage_test.py node                 # T4
```
60-second polling retest (E1-T7): adds poller package nel-customer-facing (HTTP on nel-web01 every 60 s, every other
setting copied from example1), restarts Horizon, then repeats the timed service outages:
```bash
bash e1_fast_poll.sh            # undo: bash e1_fast_poll.sh --undo
python -u e1_outage_test.py service --runs 3 | tee ../evidence/E1-14_fast-poll-runs.txt
```
E-mail notification test (E1-T8, E1-N3): a local test mail server (Mailpit, `mail` in docker-compose.yml) receives
OpenNMS's notices; nothing leaves the lab. The set-up turns notifications on and points OpenNMS's mail settings at it:
```bash
bash e1_notify_setup.sh                 # undo: bash e1_notify_setup.sh --undo
# then give the admin user an e-mail address in the web UI (Configure Users > admin > Modify)
python -u e1_notify_test.py --runs 3 | tee ../evidence/E1-16_notify-runs.txt
python -u e1_notify_test.py --negative | tee ../evidence/E1-17_notify-negative.txt
```
Syslog (E1-09):
```bash
docker exec nel-srv01 logger -n 10.99.0.10 -P 10514 -d -t nel-poc "MON-04 test: disk warning on nel-srv01"
```
Performance (E1-10), after 20+ minutes of collection:
```bash
docker exec nel-srv01 sh -c 'dd if=/dev/zero bs=1M count=3000 | gzip > /dev/null'
```
Results land in `../evidence/E1-results.csv`.
