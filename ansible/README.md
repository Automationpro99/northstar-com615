# E3 - Ansible configuration management (Tested)

Run everything from inside `ansible/` with the venv active. Two scripts do it all and save the evidence:
```bash
bash e3_linux.sh      # Linux half: two Ubuntu containers
bash e3_network.sh    # network half: shared Cat9k sandbox (asks for the sandbox login, stores it only in Ansible Vault)
```
On the shared sandbox the banner and syslog tasks are skipped (SHARED_LAB=true) because they would change what every
other user sees; backups stay out of Git because they contain password hashes. The steps the scripts run:

## Linux half (runs on the Mac)
```bash
bash make-lab-key.sh
docker build -t nel-linux linux-target
docker run -d --name nel-srv11 -p 127.0.0.1:2221:22 nel-linux
docker run -d --name nel-srv12 -p 127.0.0.1:2222:22 nel-linux
ansible-inventory --graph | tee ../evidence/E3-01_inventory.txt
ansible-playbook playbooks/linux_standard.yml --limit linux --check --diff | tee ../evidence/E3-L0_check.txt
{ time ansible-playbook playbooks/linux_standard.yml --limit linux ; } 2>&1 | tee ../evidence/E3-L1_run1.txt
{ time ansible-playbook playbooks/linux_standard.yml --limit linux ; } 2>&1 | tee ../evidence/E3-L2_run2.txt
docker stop nel-srv12 && ansible-playbook playbooks/linux_standard.yml --limit linux 2>&1 | tee ../evidence/E3-11_unreachable.txt; docker start nel-srv12
```

## Network half (needs an IOS XE device)
```bash
export IOSXE_HOST=...  LOOP_ID=77
mkdir -p group_vars/iosxe && ansible-vault create group_vars/iosxe/vault.yml      # vault_iosxe_user: ...  vault_iosxe_pass: ...
V="--vault-password-file ~/.nel_vault_pass"          # or use --ask-vault-pass
head -1 group_vars/iosxe/vault.yml | tee ../evidence/E3-02_vault-header.txt
ansible-playbook playbooks/backup.yml $V | tee ../evidence/E3-03_backup.txt && ls -l backups/ | tee -a ../evidence/E3-03_backup.txt
ansible-playbook playbooks/network_standard.yml $V --check --diff | tee ../evidence/E3-04_check-diff.txt
{ time ansible-playbook playbooks/network_standard.yml $V ; } 2>&1 | tee ../evidence/E3-05_run1.txt
{ time ansible-playbook playbooks/network_standard.yml $V ; } 2>&1 | tee ../evidence/E3-06_run2.txt
# drift: change the login banner by hand over SSH, then:
ansible-playbook playbooks/network_standard.yml $V | tee ../evidence/E3-08_drift.txt
ansible-playbook playbooks/backup.yml $V -e vault_iosxe_pass=wrong 2>&1 | tee ../evidence/E3-10_wrong-creds.txt
```
