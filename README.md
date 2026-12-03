# Northstar Engineering Ltd - COM615 consultancy PoC

Proof-of-concept work for the COM615 individual consultancy report. Each folder holds one experiment and can be re-run on its own.

| Folder | Experiment | Requirements |
| --- | --- | --- |
| `monitoring/` | E1 OpenNMS monitoring: outages, SNMPv3, syslog, performance | MON-01 to MON-05, SEC-01 |
| `programmability/` | E2 RESTCONF / NETCONF read, change, rollback; E6 Redfish | CFG-01 to CFG-03, PRV-02 |
| `ansible/` | E3 backups and idempotent standard configuration | AUT-01 to AUT-03, OPS-01 |
| `aci/` | E4 data-centre policy as code on APIC | DC-01, DC-02 |
| `sdwan/` | E5 read-only SD-WAN Manager investigation | WAN-01, MON-06 |
| `designs/` | D1 firewall/DMZ and D2 SASE/SSE designs (not tested) | EXT-01, EXT-02, ACC-01 |
| `requirements/` | Requirements register v1, v2 and change log | All |
| `evidence/` | Screenshots, logs and result files | All |

## Order of work

1. `source ~/com615/bin/activate` then `bash preflight.sh | tee evidence/preflight.txt` and fix anything MISSING.
2. `bash setup-screenshots.sh` so screenshots land in `evidence/`.
3. E1 (runs on the Mac): see `monitoring/README.md`.
4. E3 Linux half (runs on the Mac): see `ansible/README.md`.
5. E2 + E3 network half: needs an IOS XE device (uni lab CSR1kv/C9200L or a Cisco sandbox).
6. E4, E5: need the Cisco APIC and SD-WAN sandboxes, if available.

Record every test in `test-log.md`. Never commit `.env`, vault passwords or screenshots showing credentials.
