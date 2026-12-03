#!/usr/bin/env bash
# E1 retest (MON-01): shorter polling for a customer-facing service.
#
# Adds poller package "nel-customer-facing" to OpenNMS: HTTP on nel-web01 (10.99.0.21) every 60 s
# instead of every 300 s. The HTTP service settings and downtime model are copied from the default
# package "example1", so the polling interval is the ONLY thing that changes. The package goes after
# every other package, because OpenNMS applies the last matching package to a service.
# Horizon is then restarted so Pollerd loads it, and the script checks the package survived the restart.
#
# Usage, from monitoring/ with the stack running (docker compose up -d):
#   bash e1_fast_poll.sh            add the package, restart Horizon, wait until it is back
#   bash e1_fast_poll.sh --undo     put the original poller configuration back and restart
set -euo pipefail
cd "$(dirname "$0")"
EV=../evidence
F=/opt/opennms/etc/poller-configuration.xml
PKG=nel-customer-facing
BEFORE="$EV/E1-13a_poller-config-before.xml"

wait_for_horizon() {
  echo "Waiting for OpenNMS to come back (usually 2-4 min)..."
  for i in $(seq 1 60); do
    code=$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8980/opennms/login.jsp || true)
    [ "$code" = 200 ] && { echo "OpenNMS is up ($(date '+%H:%M:%S'))."; return 0; }
    sleep 10
  done
  echo "OpenNMS did not come back within 10 min. Run: docker logs --tail 50 horizon"; exit 1
}

if [ "${1:-}" = "--undo" ]; then
  [ -f "$BEFORE" ] || { echo "No saved original at $BEFORE - nothing to undo."; exit 1; }
  docker exec -i horizon sh -c "cat > $F" < "$BEFORE"
  docker restart horizon >/dev/null
  wait_for_horizon
  echo "Original poller configuration restored."
  exit 0
fi

docker exec horizon cat "$F" > /tmp/nel-poller.xml
if grep -q "name=\"$PKG\"" /tmp/nel-poller.xml; then
  echo "Package $PKG is already in the configuration - not adding it twice."
else
  cp /tmp/nel-poller.xml "$BEFORE"
  python3 - /tmp/nel-poller.xml /tmp/nel-poller-new.xml "$PKG" <<'PY'
import copy, sys, xml.etree.ElementTree as ET
src, dst, name = sys.argv[1:4]
root = ET.parse(src).getroot()
ns = root.tag[:root.tag.index('}') + 1] if root.tag.startswith('{') else ''
if ns:
    ET.register_namespace('', ns[1:-1])
pkgs = root.findall(ns + 'package')
base = next(p for p in pkgs if p.get('name') == 'example1')
http = next(s for s in base.findall(ns + 'service') if s.get('name') == 'HTTP')
new = ET.Element(ns + 'package', {'name': name})
ET.SubElement(new, ns + 'filter').text = "IPADDR != '0.0.0.0'"
ET.SubElement(new, ns + 'include-range', {'begin': '10.99.0.21', 'end': '10.99.0.21'})
new.append(copy.deepcopy(base.find(ns + 'rrd')))
svc = copy.deepcopy(http)
old = svc.get('interval')
svc.set('interval', '60000')
new.append(svc)
for d in base.findall(ns + 'downtime'):
    new.append(copy.deepcopy(d))
root.insert(list(root).index(pkgs[-1]) + 1, new)
ET.ElementTree(root).write(dst, xml_declaration=True, encoding='UTF-8')
ET.parse(dst)  # fails loudly if the result is not valid XML
print(f"Added package '{name}': HTTP on 10.99.0.21 every 60000 ms (example1 uses {old} ms), "
      f"placed after '{pkgs[-1].get('name')}', the last of {len(pkgs)} existing package(s).")
PY
  docker exec -i horizon sh -c "cat > $F" < /tmp/nel-poller-new.xml
  echo "Restarting Horizon so Pollerd loads the new package..."
  docker restart horizon >/dev/null
  wait_for_horizon
fi

docker exec horizon cat "$F" > "$EV/E1-13c_poller-config-after.xml"
if grep -q "name=\"$PKG\"" "$EV/E1-13c_poller-config-after.xml"; then
  echo "OK: package $PKG is in the live configuration after the restart (saved as E1-13c)."
else
  echo "PROBLEM: the package is missing after the restart - send Claude this output."; exit 1
fi
echo
echo "Next:"
echo " 1. In OpenNMS open node nel-web01, click the HTTP service, and check it shows"
echo "    polling package '$PKG' with a 60000 ms interval. Screenshot that page (E1-13b)."
echo " 2. Run the outage test, exactly as before:"
echo "    python -u e1_outage_test.py service --runs 3 | tee ../evidence/E1-14_fast-poll-runs.txt"
