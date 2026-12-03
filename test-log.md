# Test log (Appendix B)

Fill Actual / Result / Figure as you go. Expected results come from the requirements register.

| Test | Date and time | Requirement | Steps | Expected | Actual | Result | Figure |
| --- | --- | --- | --- | --- | --- | --- | --- |
| E1-T1..T3 | 3 Dec 2026, 07:24-08:04 | MON-01, MON-02, MON-05 | `e1_outage_test.py service --runs 3` | nodeLostService alarm without a user report; auto-clear on recovery | Alarm raised with no user report after 248, 182 and 176 s (mean 202 s; all inside the 300 s poll interval). Cleared 300, 30 and 15 s after restore (run 1 restored after the outage passed 5 min, so the 30 s downtime polling had dropped back to 300 s). Repeat faults reduced into one alarm (id 2). Acknowledged by admin 07:32:18. Evidence: E1-results.csv, E1-05, E1-05a, E1-05b, E1-06, E1-07 | Pass | 4, 5 |
| E1-F2 | 3 Dec 2026, 08:05-08:14 | MON-01 | Node failure simulated with `docker pause nel-srv01` | nodeDown alarm | No nodeDown. The frozen container still answered ping (the kernel replies, not a process), so ICMP stayed 100% up; OpenNMS correctly raised only an SNMP outage (SNMP collection failed 08:08:22, SNMP outage 08:08:27, 156 s after the fault) (E1-08a). Test design flaw, not a monitoring fault: rerun as E1-T4 by disconnecting nel-srv01 from the network | Fail (test design) | |
| E1-T4 | 3 Dec 2026, 08:15-08:19 | MON-01, MON-02 | `e1_outage_test.py node` (nel-srv01 disconnected from the network) | nodeDown then nodeUp | nodeDown alarm (id 5) 197 s after the disconnect; severity rose from Minor to Major on the dashboard; restored 08:18:46, cleared 30 s later. Note: nel-srv01's SNMP outage from E1-F2 was still open at the start (E1-08b); node status is decided by ICMP, which was up until the disconnect. Evidence: E1-results.csv, E1-08b, E1-08c, E1-08d | Pass | |
| E1-T5 | 3 Dec 2026, 08:22:53 | MON-04 | `logger` on nel-srv01 to UDP 10514, priority user.warning | Syslog event on nel-srv01 | Event 44 created the same second (08:22:53), linked to node nel-srv01 and interface 10.99.0.22, UEI uei.opennms.org/syslogd/user/Warning, and raised alarm 6. Limitation: no event definition exists for that UEI, so it shows as Indeterminate with the generic text "An event with no matching configuration..." instead of Warning and the message. Fix: add an event definition or syslog match rule per message type. Evidence: E1-09, E1-09a, E1-09_syslog-sent.txt | Pass, with limitation | |
| E1-T6 | 3 Dec 2026, 08:22:56-08:32:56 | MON-03 | Two busy loops on nel-srv01 for 10 min (E1-10_cpu-load.txt) | Spike on SNMPv3 performance graph | CPU Usage: user CPU max 203.5% of one core (two cores busy). CPU Statistics: utilisation rose to 20.7% (2 of the 10 reported cores), 1-min load average peaked at 4.29. Network and TCP graphs stayed flat, as expected. Evidence: E1-10, E1-10b | Pass | 6 |
| E1-N1 | 3 Dec 2026, 07:23 | SEC-01, MON-03 | snmpwalk wrong key; snmpwalk v2c | Authentication failure; timeout | Correct SNMPv3 user and keys returned the system group (E1-03a); wrong key: "Authentication failure" (E1-03b); v2c 'public': "Timeout: No Response" (E1-03c) | Pass | |
| E1-N2 | 3 Dec 2026, 07:03 | SEC-01 | REST call with admin/admin after the password change | 401 | admin/admin 401; new password 200 (E1-02) | Pass | |
| E1-F1 | 3 Dec 2026, 07:05-07:12 | MON-04 | Enable Syslogd by editing service-configuration.xml (vendor method), restart | Syslogd enabled after restart | Edit overwritten at container start: enabled="false" again (E1-12). Cause: image rebuilds the file from CORE_SERVICE_* variables. Fix: CORE_SERVICE_SYSLOGD_ENABLED in docker-compose.yml; UDP 10514 listening, Syslogd started 07:12:05 (E1-12) | Fail, then fixed | |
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
