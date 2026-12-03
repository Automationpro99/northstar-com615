#!/usr/bin/env bash
# E1 notification test set-up (MON-01, MON-05): e-mail notices from OpenNMS to a local test mail server.
#   - starts the "mail" service from docker-compose.yml (Mailpit: SMTP on 10.99.0.25:1025, inbox on http://localhost:8025)
#   - points javamail-configuration.properties at it (no external mail server, no credentials)
#   - turns notifications on globally (notifd-configuration.xml; they are off in a fresh install)
#   - checks that the nodeLostService notice is on, and switches it on if it is not
#   - restarts Horizon so all of this is loaded, then checks it survived the restart
# Before/after copies go to ../evidence/E1-15*. Nothing here holds a password.
#
# Usage, from monitoring/ with the stack running:
#   bash e1_notify_setup.sh            set up
#   bash e1_notify_setup.sh --undo     put the original mail and notification settings back, stop the mail server
set -euo pipefail
cd "$(dirname "$0")"
EV=../evidence
E=/opt/opennms/etc
MAILIP=10.99.0.25

wait_for_horizon() {
  echo "Waiting for OpenNMS to come back (usually 2-4 min)..."
  for i in $(seq 1 60); do
    code=$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8980/opennms/login.jsp || true)
    [ "$code" = 200 ] && { echo "OpenNMS is up ($(date '+%H:%M:%S'))."; return 0; }
    sleep 10
  done
  echo "OpenNMS did not come back within 10 min. Run: docker logs --tail 50 horizon"; exit 1
}
put() { docker exec -i horizon sh -c "cat > $E/$1" < "$2"; }

if [ "${1:-}" = "--undo" ]; then
  put javamail-configuration.properties "$EV/E1-15a_javamail-before.properties"
  put notifd-configuration.xml "$EV/E1-15b_notifd-before.xml"
  [ -f "$EV/E1-15d_notifications-before.xml" ] && put notifications.xml "$EV/E1-15d_notifications-before.xml"
  docker compose stop mail >/dev/null || true
  docker restart horizon >/dev/null; wait_for_horizon
  echo "Original mail and notification settings restored; mail server stopped."; exit 0
fi

echo "== 1. Test mail server"
docker compose up -d mail
for i in $(seq 1 15); do curl -s -o /dev/null http://localhost:8025/api/v1/messages && break; sleep 2; done
curl -s -o /dev/null -w "Mailpit API answered HTTP %{http_code}\n" http://localhost:8025/api/v1/messages

echo "== 2. OpenNMS mail settings (javamail-configuration.properties)"
docker exec horizon sh -c "cat $E/javamail-configuration.properties 2>/dev/null || true" > /tmp/nel-javamail.properties
[ -f "$EV/E1-15a_javamail-before.properties" ] || cp /tmp/nel-javamail.properties "$EV/E1-15a_javamail-before.properties"
python3 - /tmp/nel-javamail.properties "$MAILIP" <<'PY'
import re, sys
p, ip = sys.argv[1:3]
want = {
    "org.opennms.core.utils.useJMTA": "false",          # send through a mail server, not direct to the recipient's MX
    "org.opennms.core.utils.transport": "smtp",
    "org.opennms.core.utils.mailHost": ip,
    "org.opennms.core.utils.smtpport": "1025",
    "org.opennms.core.utils.authenticate": "false",
    "org.opennms.core.utils.smtpssl.enable": "false",
    "org.opennms.core.utils.starttls.enable": "false",
    "org.opennms.core.utils.fromAddress": "opennms@nel.example",
}
keep = [l for l in open(p).read().splitlines()
        if not any(re.match(r"\s*#?\s*" + re.escape(k) + r"\s*=", l) for k in want)]
keep += ["", "# NEL PoC, E1 notification test: local Mailpit test server, no external mail, no credentials"]
keep += [f"{k}={v}" for k, v in want.items()]
open(p, "w").write("\n".join(keep) + "\n")
print(f"Mail host set to {ip}:1025 (SMTP, no authentication, no direct MX delivery)")
PY
put javamail-configuration.properties /tmp/nel-javamail.properties

echo "== 3. Notifications on globally (notifd-configuration.xml)"
docker exec horizon cat $E/notifd-configuration.xml > /tmp/nel-notifd.xml
[ -f "$EV/E1-15b_notifd-before.xml" ] || cp /tmp/nel-notifd.xml "$EV/E1-15b_notifd-before.xml"
python3 - /tmp/nel-notifd.xml <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
m = re.search(r'<notifd-configuration\b[^>]*?\bstatus="(on|off)"', s)
if not m:
    sys.exit("Could not find the status attribute in notifd-configuration.xml - send Claude this output.")
print(f"Global notification status was '{m.group(1)}'; setting it to 'on'")
s = s[:m.start(1)] + "on" + s[m.end(1):]
open(p, "w").write(s)
PY
put notifd-configuration.xml /tmp/nel-notifd.xml

echo "== 4. Is there a notice for nodeLostService, and is it on? (notifications.xml)"
docker exec horizon cat $E/notifications.xml > /tmp/nel-notifications.xml
[ -f "$EV/E1-15d_notifications-before.xml" ] || cp /tmp/nel-notifications.xml "$EV/E1-15d_notifications-before.xml"
python3 - /tmp/nel-notifications.xml <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
for m in re.finditer(r"<notification\b[^>]*>.*?</notification>", s, re.S):
    block = m.group(0)
    if "uei.opennms.org/nodes/nodeLostService<" not in block:
        continue
    head = re.match(r"<notification\b[^>]*>", block).group(0)
    name = re.search(r'name="([^"]*)"', head).group(1)
    st = re.search(r'status="(\w+)"', head).group(1)
    dest = re.search(r"<destinationPath>(.*?)</destinationPath>", block)
    print(f'Notice "{name}": status {st}, destination path {dest.group(1) if dest else "?"}')
    if st != "on":
        s = s.replace(head, head.replace(f'status="{st}"', 'status="on"'), 1)
        open(p, "w").write(s)
        print("  -> switched on")
    break
else:
    sys.exit("No notice for nodeLostService found. In OpenNMS add one under Configure Notifications > "
             "Configure Event Notifications, then rerun this script.")
PY
put notifications.xml /tmp/nel-notifications.xml

echo "== 5. Restart Horizon so the mail and notification settings are loaded"
docker restart horizon >/dev/null
wait_for_horizon
docker exec horizon cat $E/javamail-configuration.properties > "$EV/E1-15c_javamail-after.properties"
docker exec horizon cat $E/notifd-configuration.xml > "$EV/E1-15e_notifd-after.xml"
if grep -q "mailHost=$MAILIP" "$EV/E1-15c_javamail-after.properties" && grep -qE 'notifd-configuration[^>]*status="on"' "$EV/E1-15e_notifd-after.xml"; then
  echo "OK: mail host and notification status survived the restart (saved as E1-15c and E1-15e)."
else
  echo "PROBLEM: a setting did not survive the restart - send Claude this output."; exit 1
fi
rm -f /tmp/nel-javamail.properties /tmp/nel-notifd.xml /tmp/nel-notifications.xml

cat <<'TXT'

Next:
 1. In OpenNMS give the admin user an e-mail address (the Email-Admin path sends to the Admin group):
    Administration > Configure OpenNMS > Configure Users, Groups and On-Call Roles > Configure Users >
    admin > Modify > Email: noc@nel.example > Finish.
    The bell icon at the top should no longer be red (notifications on).
 2. Run the timed test, then the negative test:
    python -u e1_notify_test.py --runs 3 | tee ../evidence/E1-16_notify-runs.txt
    python -u e1_notify_test.py --negative | tee ../evidence/E1-17_notify-negative.txt
 3. Open http://localhost:8025 and screenshot one received notice for the evidence.
TXT
