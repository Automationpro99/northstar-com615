# E4 - ACI policy as code (Sandbox-tested)
```bash
export APIC_HOST=... APIC_USER=... APIC_PASS=... MY_INITIALS=DD
ansible-playbook aci/nel_tenant.yml --syntax-check
{ time ansible-playbook aci/nel_tenant.yml ; } 2>&1 | tee evidence/E4-01_run1.txt
{ time ansible-playbook aci/nel_tenant.yml ; } 2>&1 | tee evidence/E4-02_run2.txt
APIC_PASS=wrong ansible-playbook aci/nel_tenant.yml 2>&1 | tee evidence/E4-05_wrong-creds.txt
```
Run from the project root. Delete only your own tenant afterwards.
