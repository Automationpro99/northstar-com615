#!/usr/bin/env bash
# E1 set-up as code (Tested):
#   E1-03  SNMPv3 checks straight against the agent (right key, wrong key, v2c)
#   E1-04  SNMPv3 credentials for 10.99.0.22 and requisition NEL-PoC, pushed through the OpenNMS REST API
# Usage, from monitoring/:   bash e1_setup.sh    (it asks for your OpenNMS admin password; nothing shows as you type)
set -uo pipefail
cd "$(dirname "$0")"
set -a; source .env; set +a
EV=../evidence
NET=nel-monitoring_nelnet
B=http://localhost:8980/opennms/rest
onms() { curl -s -u "admin:$ONMS_PASS" "$@"; }
mask() { sed -E -e 's#(<(authPassPhrase|privPassPhrase)>)[^<]*#\1********#g' \
                -e 's#("(authPassPhrase|privPassPhrase)"[[:space:]]*:[[:space:]]*")[^"]*#\1********#g'; }

ONMS_PASS="${ONMS_PASS:-}"
for attempt in 1 2 3 4; do
  if [ -n "$ONMS_PASS" ]; then
    code=$(onms -o /dev/null -w '%{http_code}' "$B/alarms/count")
    [ "$code" = 200 ] && { echo "Login OK."; break; }
    [ "$code" = 401 ] || { echo "OpenNMS answered HTTP $code - is it still starting? Try again in a minute."; exit 1; }
    echo "OpenNMS refused that password (${#ONMS_PASS} characters)."
  fi
  [ "$attempt" = 4 ] && { echo "Still refused after 3 tries. Log in at http://localhost:8980/opennms to check the password."; exit 1; }
  read -rsp "OpenNMS admin password (nothing shows as you type): " ONMS_PASS; echo
done

echo "== E1-03 SNMPv3 against the agent =="
snmp() { docker run --rm --network "$NET" nel-snmp-agent "$@" 2>&1; }
echo "-- a) right user + keys (expect system values)"
snmp snmpwalk -v3 -l authPriv -u nelmon -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV" 10.99.0.22 1.3.6.1.2.1.1 | tee "$EV/E1-03a_v3-ok.txt"
echo "-- b) wrong auth key (expect Authentication failure)"
snmp snmpwalk -v3 -l authPriv -u nelmon -a SHA -A wrongpassword123 -x AES -X "$SNMP_PRIV" 10.99.0.22 1.3.6.1.2.1.1 | tee "$EV/E1-03b_v3-wrongkey.txt"
echo "-- c) SNMPv2c community 'public' (expect Timeout: v2c is off)"
snmp snmpwalk -v2c -c public -t 2 -r 1 10.99.0.22 1.3.6.1.2.1.1 | tee "$EV/E1-03c_v2c.txt"

echo; echo "== E1-04 OpenNMS set-up through the REST API =="
echo "-- SNMPv3 credentials for 10.99.0.22 (passphrases go in on stdin, never on a command line)"
code=$(printf '<snmp-info><version>v3</version><port>161</port><timeout>3000</timeout><retries>1</retries><securityName>nelmon</securityName><securityLevel>3</securityLevel><authProtocol>SHA</authProtocol><authPassPhrase>%s</authPassPhrase><privProtocol>AES</privProtocol><privPassPhrase>%s</privPassPhrase></snmp-info>' "$SNMP_AUTH" "$SNMP_PRIV" \
  | onms -o /dev/null -w '%{http_code}' -X PUT -H 'Content-Type: application/xml' --data-binary @- "$B/snmpConfig/10.99.0.22")
{ echo "PUT /rest/snmpConfig/10.99.0.22 -> HTTP $code"; echo "Read back (passphrases masked):"; onms -H 'Accept: application/xml' "$B/snmpConfig/10.99.0.22" | mask; echo; } | tee "$EV/E1-04a_snmpv3-config.txt"

echo "-- requisition NEL-PoC (requisition-NEL-PoC.xml) and import"
{ echo "POST /rest/requisitions -> HTTP $(onms -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/xml' --data-binary @requisition-NEL-PoC.xml "$B/requisitions")"
  echo "PUT  /rest/requisitions/NEL-PoC/import -> HTTP $(onms -o /dev/null -w '%{http_code}' -X PUT "$B/requisitions/NEL-PoC/import")"; } | tee "$EV/E1-04b_requisition-import.txt"

echo "-- waiting for both nodes to be scanned (up to 5 min)..."
for i in $(seq 1 30); do
  onms -H 'Accept: application/json' "$B/nodes?limit=0" > /tmp/nel_nodes.json
  n=$(jq '[.node[]? | select(.foreignSource=="NEL-PoC")] | length' /tmp/nel_nodes.json 2>/dev/null || echo 0)
  s=$(jq -r '.node[]? | select(.label=="nel-srv01") | .sysObjectId // empty' /tmp/nel_nodes.json 2>/dev/null)
  [ "$n" = 2 ] && [ -n "$s" ] && break
  sleep 10
done
{ echo "Nodes in NEL-PoC after import ($(date '+%H:%M:%S')):"
  jq '[.node[]? | select(.foreignSource=="NEL-PoC") | {id, label, foreignId, sysName, sysLocation, sysObjectId}]' /tmp/nel_nodes.json; } | tee "$EV/E1-04c_nodes.txt"
[ -n "${s:-}" ] && echo "OK: nel-srv01 answered OpenNMS over SNMPv3 (sysObjectId $s)" || echo "CHECK: nel-srv01 has no SNMP data yet - send Claude the output above"
