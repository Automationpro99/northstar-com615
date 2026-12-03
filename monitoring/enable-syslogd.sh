#!/usr/bin/env bash
# E1: turns on OpenNMS Syslogd (off by default), restarts Horizon and checks it stayed on.
# RESULT 3 Dec 2026: the edit is overwritten when the container starts (E1-12). Superseded by
# CORE_SERVICE_SYSLOGD_ENABLED in docker-compose.yml. Kept as a record of the failed first attempt.
# Run from anywhere:  bash monitoring/enable-syslogd.sh   (or  bash enable-syslogd.sh  inside monitoring/)
set -uo pipefail
cd "$(dirname "$0")"
OUT=../evidence/E1-12_syslogd-enabled.txt
docker cp horizon:/opt/opennms/etc/service-configuration.xml . || exit 1
python3 - <<'EOF' | tee "$OUT"
import re
s = open("service-configuration.xml").read()
i = s.index("OpenNMS:Name=Syslogd"); j = s.rfind("<service", 0, i); k = s.index(">", j)
tag = s[j:k+1]
new = re.sub(r'enabled="false"', 'enabled="true"', tag) if "enabled=" in tag else tag.replace("<service", '<service enabled="true"', 1)
open("service-configuration.xml", "w").write(s[:j] + new + s[k+1:])
print("before:", tag, "\nafter: ", new)
EOF
docker cp service-configuration.xml horizon:/opt/opennms/etc/service-configuration.xml || exit 1
docker exec -u 0 horizon sh -c 'chown opennms:opennms /opt/opennms/etc/service-configuration.xml; chmod 644 /opt/opennms/etc/service-configuration.xml'
docker restart horizon
echo "Waiting for OpenNMS to come back (usually 3-5 min)..."
until [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8980/opennms/login.jsp)" = 200 ]; do sleep 10; done
echo READY
echo "--- after restart, Syslogd entry in the live config:" | tee -a "$OUT"
docker exec horizon grep -B1 'OpenNMS:Name=Syslogd' /opt/opennms/etc/service-configuration.xml | tee -a "$OUT"
echo "--- nel-srv01 (SNMP agent) last 5 log lines:"
docker logs nel-srv01 2>&1 | tail -5
