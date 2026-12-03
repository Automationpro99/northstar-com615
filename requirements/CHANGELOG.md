# Requirements change log, v1 -> v2

| Requirement | Change | Trigger | Effect on design or plan |
| --- | --- | --- | --- |
| MON-01, MON-02 | One site -> all sites, including the acquired company | Acquisition and growth | Remote OpenNMS Minion per site designed (MON-06) |
| AUT-02 | Devices only -> devices (C1000s, servers) plus controller APIs | ACI, SD-WAN and FMC are controller-based | E4 automates APIC, not a switch |
| CFG-02 | Unchanged, but at risk | SD-WAN controller mode would hand router config to SD-WAN Manager | Conflict recorded for the conclusions |
| PRV-01 | Should -> Could | Part 2 work took priority; limited lab access | E6 optional |
| SEC-01 | Segmentation and OT isolation (VLAN 50) raised to Must | External hosting; programme emphasis on resilience and cyber security | DC-01, EXT-01, D1 added |
| AUT-01 | Acceptance evidence: "timestamped file per device in Git" -> "timestamped file per device in a protected store, outside Git, with its SHA-256 recorded" | E3 testing (3 Dec 2026): a running-config backup contains password hashes, so committing it would break AUT-03 | Backups listed in .gitignore; hash and line count kept in evidence/E3-03 |
