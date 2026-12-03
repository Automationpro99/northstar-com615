# Test log (Appendix B)

Fill Actual / Result / Figure as you go. Expected results come from the requirements register.

| Test | Date and time | Requirement | Steps | Expected | Actual | Result | Figure |
| --- | --- | --- | --- | --- | --- | --- | --- |
| E1-T1..T3 | | MON-01, MON-05 | `e1_outage_test.py service --runs 3` | nodeLostService alarm without a user report; auto-clear on recovery | see evidence/E1-results.csv | | 4, 5 |
| E1-T4 | | MON-01 | `e1_outage_test.py node` | nodeDown then nodeUp | | | |
| E1-T5 | | MON-04 | logger to UDP 10514 | Syslog event on nel-srv01 | | | |
| E1-T6 | | MON-03 | CPU load on nel-srv01 | Spike on SNMPv3 performance graph | | | 6 |
| E1-N1 | | SEC-01, MON-03 | snmpwalk wrong key; snmpwalk v2c | Authentication failure; timeout | | | |
| E2-T1 | | CFG-01 | NETCONF caps + get-schema; RESTCONF GET | Capabilities listed; 200 JSON | | | |
| E2-T2 | | CFG-02 | PUT twice; CLI check | 201 then 204; CLI matches | | | 7 |
| E2-T3 | | CFG-02 | NETCONF edit-config | Description changed; session listed | | | |
| E2-N1 | | SEC-01, CFG-02 | wrong password; invalid IP; missing interface | 401; 400; 404; nothing changed | | | 8 |
| E2-T4 | | CFG-02 | DELETE | 204, then 404; CLI shows loopback gone | | | |
| E2-T5 | | CFG-03 | multi_read.py | Table for every device + run time | | | |
| E3-T1 | | AUT-01, OPS-01 | backup.yml | Timestamped .cfg per device, committed | | | |
| E3-T2 | | AUT-02 | network_standard.yml x2 | Run 1 changed > 0; run 2 changed = 0 | | | 9 |
| E3-T3 | | AUT-02 | linux_standard.yml x2 | Run 1 changed = 5; run 2 changed = 0 | | | |
| E3-T4 | | AUT-02 | manual banner change, rerun | changed = 1, banner restored | | | 10 |
| E3-N1 | | SEC-01, AUT-03 | wrong password; stopped server; vault header | Auth failure; UNREACHABLE for one host only; ciphertext | | | |
| E4-T1 | | DC-01, DC-02 | nel_tenant.yml x2 | Run 2 changed = 0; 8 relations, none DevTest -> web-to-prod | | | 11 |
| E4-N1 | | SEC-01 | wrong APIC password | Authentication error, nothing changed | | | |
| E5-T1 | | WAN-01 | sdwan_inventory.py | All edges from one call + time | | | 12 |
