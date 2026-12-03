# Requirements register v1 - from Case Study Part 1 (Week 1)

Formalised from the Part 1 release; MoSCoW priorities; each requirement states a need, not a product.

| ID | The solution shall... | Type | Priority | FCAPS | Source | Acceptance evidence |
| --- | --- | --- | --- | --- | --- | --- |
| MON-01 | detect loss of availability of in-scope devices and services and raise an alarm without a user report | Functional | Must | Fault | "engineers frequently discover failures only after users report them" | Controlled outage raises an alarm; detection time measured over 3 runs |
| MON-02 | give one central view of the status of all in-scope devices and services | Functional | Must | Fault | "no centralised network-management platform" | Dashboard lists every PoC node and flags the failed one |
| MON-03 | collect interface and system performance data over SNMPv3 with authentication and encryption | Functional + security | Should | Performance, Security | Task 1 names SNMP/SNMPv3 | Graphs for an SNMPv3 node; SNMPv2c query times out |
| MON-04 | turn device syslog messages into events linked to the sending node | Functional | Should | Fault | Task 1 names syslog | Test message appears as an event on the correct node |
| MON-05 | support investigation to resolution: acknowledge, history, auto-clear on recovery | Functional | Must | Fault, Accounting | device -> resource -> event -> alarm -> investigation -> resolution | Alarm acknowledged by a named user, cleared automatically after recovery |
| CFG-01 | read configuration and operational state as structured, model-based data | Functional | Must | Configuration | Task 2 | RESTCONF JSON and NETCONF XML for ietf-interfaces |
| CFG-02 | make a controlled configuration change through an API, verify it and reverse it | Functional | Must | Configuration | Task 2 example | PUT 201/204; GET and CLI agree; DELETE restores baseline |
| CFG-03 | retrieve the same information from several devices in one run | Functional | Should | Configuration | Task 2 "small Python application" | One table for 2+ targets |
| AUT-01 | back up network configurations centrally and repeatably | Functional | Must | Configuration | Task 3; Week 5 example R-03 | Timestamped file per device in Git; unreachable device reported, others continue |
| AUT-02 | apply a standard configuration to several systems idempotently | Functional | Must | Configuration | Task 3 | Run 1 changed > 0; run 2 changed = 0; state checked by a second method |
| AUT-03 | keep credentials out of playbooks, inventories and the repository | Non-functional | Must | Security | Week 3 security controls | Vault-encrypted variables; no plaintext secrets in the repo |
| PRV-01 | build a Linux server from bare metal with no manual install steps, then hand it to Ansible | Functional | Should | Configuration | Task 4 | PXE boot, unattended install, Ansible reaches the host |
| PRV-02 | query and control server power out-of-band | Functional | Could | Configuration | Week 4 Redfish lab | GET PowerState; authorised graceful shutdown verified |
| SEC-01 | make management access authenticated, encrypted and attributable to a named user | Non-functional | Must | Security | "security, reliability and appropriate administrative control" | Wrong credentials rejected; no Telnet or SNMPv2c |
| OPS-01 | record every configuration change and incident consistently | Non-functional | Should | Accounting | "recorded inconsistently using email and spreadsheets" | Every change a Git commit; every fault has alarm history |
| CON-01 | (Constraint) work with the existing estate: C1000 access, C9200 core, C8200L routers, Firepower 1010s, Dell servers | Constraint | - | - | Hardware inventory | Each design choice names the devices it covers |
| CON-02 | (Constraint) lab and sandbox only; no production change; about 12 accelerated weeks | Constraint | - | - | Part 1 scenario | - |
