#!/usr/bin/env bash
# Checks the tools the experiments need. Run from this folder:  bash preflight.sh | tee evidence/preflight.txt
ok()  { printf "  OK       %s\n" "$1"; }
bad() { printf "  MISSING  %s  ->  %s\n" "$1" "$2"; }
echo "COM615 preflight - $(date)"
if command -v docker >/dev/null && docker info >/dev/null 2>&1; then ok "Docker running ($(docker --version | cut -d, -f1))"
else bad "Docker Desktop (running)" "install from docker.com/products/docker-desktop (Apple silicon), start it, Settings > Resources > Memory 8 GB"; fi
docker compose version >/dev/null 2>&1 && ok "docker compose" || bad "docker compose" "comes with Docker Desktop"
[ -n "$VIRTUAL_ENV" ] && ok "Python venv active ($VIRTUAL_ENV)" || bad "Python venv" "source ~/com615/bin/activate"
command -v ansible-playbook >/dev/null && ok "$(ansible --version | head -1)" || bad "ansible" "activate the venv"
for c in cisco.ios cisco.aci ansible.netcommon; do
  ansible-galaxy collection list 2>/dev/null | grep -q "^$c " && ok "collection $c" || bad "collection $c" "ansible-galaxy collection install $c"
done
python -c "import ncclient, requests" 2>/dev/null && ok "python: ncclient, requests" || bad "ncclient/requests" "pip install ncclient requests"
command -v pyang >/dev/null && ok "pyang" || bad "pyang" "pip install pyang"
command -v jq >/dev/null && ok "jq" || bad "jq" "brew install jq"
[ -f ~/.ssh/nel_lab_ed25519 ] && ok "lab SSH key" || bad "lab SSH key" "bash ansible/make-lab-key.sh"
[ -f monitoring/.env ] && ok "monitoring/.env" || bad "monitoring/.env" "bash monitoring/make-env.sh"
