# E1 - OpenNMS monitoring (Tested)

```bash
cd monitoring
bash make-env.sh                         # random passwords into .env (never commit it)
set -a && source .env && set +a
docker compose up -d --build
docker compose ps | tee ../evidence/E1-01_compose.txt     # screenshot too: E1-01
```
Open http://localhost:8980/opennms, sign in admin/admin, change the password when prompted (screenshot E1-02).
Then in the web UI: Configure SNMP by IP (10.99.0.22, v3, user nelmon, authPriv, SHA + AES, passphrases from .env),
and a requisition NEL-PoC with nel-web01 (10.99.0.21: ICMP, HTTP) and nel-srv01 (10.99.0.22: ICMP, SNMP). Synchronize.

Enable syslog (off by default):
```bash
docker cp horizon:/opt/opennms/etc/service-configuration.xml .
# edit: in the block containing OpenNMS:Name=Syslogd, make its <service> line <service enabled="true">
docker cp service-configuration.xml horizon:/opt/opennms/etc/service-configuration.xml
docker restart horizon
```

SNMPv3 tests (E1-03):
```bash
NET=nel-monitoring_nelnet
docker run --rm --network $NET nel-snmp-agent snmpwalk -v3 -l authPriv -u nelmon -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV" 10.99.0.22 1.3.6.1.2.1.1 | tee ../evidence/E1-03a_v3-ok.txt
docker run --rm --network $NET nel-snmp-agent snmpwalk -v3 -l authPriv -u nelmon -a SHA -A wrongpassword -x AES -X "$SNMP_PRIV" 10.99.0.22 1.3.6.1.2.1.1 2>&1 | tee ../evidence/E1-03b_v3-wrongkey.txt
docker run --rm --network $NET nel-snmp-agent snmpwalk -v2c -c public -t 2 -r 1 10.99.0.22 1.3.6.1.2.1.1 2>&1 | tee ../evidence/E1-03c_v2c.txt
```

Timed outage tests (they prompt you when to screenshot):
```bash
export ONMS_PASS='your-new-admin-password'
python e1_outage_test.py service --runs 3     # T1-T3, about 30 min
python e1_outage_test.py node                 # T4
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
