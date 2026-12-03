#!/usr/bin/env bash
# E3 Linux half (AUT-02): two Ubuntu 24.04 containers stand in for NEL servers, managed over SSH keys.
# Usage, from ansible/ with the venv active:   bash e3_linux.sh
set -uo pipefail
cd "$(dirname "$0")"
EV=../evidence
stamp() { echo "--- $(date '+%Y-%m-%d %H:%M:%S') $*"; }
echo "Building and starting nel-srv11 and nel-srv12..."
docker build -q -t nel-linux linux-target >/dev/null || exit 1
for n in 1 2; do
  docker rm -f "nel-srv1$n" >/dev/null 2>&1
  docker run -d --name "nel-srv1$n" -p "127.0.0.1:222$n:22" nel-linux >/dev/null || exit 1
done
sleep 3
{ ansible --version | head -1; python --version; } | tee "$EV/E3-00_versions.txt"
ansible-inventory --graph | tee "$EV/E3-01_inventory.txt"
{ stamp "E3-L0 preview (--check --diff)"; ansible-playbook playbooks/linux_standard.yml --check --diff; } 2>&1 | tee "$EV/E3-L0_check.txt"
{ stamp "E3-L1 run 1"; time ansible-playbook playbooks/linux_standard.yml; } 2>&1 | tee "$EV/E3-L1_run1.txt"
{ stamp "E3-L2 run 2 (expect changed=0)"; time ansible-playbook playbooks/linux_standard.yml; } 2>&1 | tee "$EV/E3-L2_run2.txt"
{ stamp "E3-L3 independent check inside each server (not via Ansible)"
  for n in 1 2; do
    echo "## nel-srv1$n"
    docker exec "nel-srv1$n" sh -c 'cat /etc/motd; grep "^PermitRootLogin" /etc/ssh/sshd_config; getent group neladmins; cat /etc/rsyslog.d/90-nel-forward.conf; dpkg -l chrony snmpd rsyslog | awk "/^ii/{print \$2, \$3}"'
  done; } 2>&1 | tee "$EV/E3-L3_verify.txt"
{ stamp "E3-11 negative: nel-srv12 stopped"; docker stop nel-srv12 >/dev/null
  ansible-playbook playbooks/linux_standard.yml; } 2>&1 | tee "$EV/E3-11_unreachable.txt"
docker start nel-srv12 >/dev/null
echo; echo "Linux half done. Evidence: $EV/E3-00, E3-01, E3-L0..L3, E3-11"
