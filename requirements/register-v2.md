# Requirements register v2 - after Case Study Part 2 (Week 6)

All v1 requirements remain unless changed in CHANGELOG.md. Added in v2:

| ID | The solution shall... | Type | Priority | FCAPS | Source | Acceptance evidence |
| --- | --- | --- | --- | --- | --- | --- |
| DC-01 | separate Corporate, Engineering, Dev/Test, Production and Infrastructure Management workloads, allowing only named flows | Functional + security | Must | Security, Configuration | Requirement 1 | 5 EPGs; contract inventory shows only intended provider/consumer pairs |
| DC-02 | define data-centre policy as code and re-apply it idempotently | Non-functional | Should | Configuration | Requirement 1 + Relationship to Phase 1 | Second Ansible run against APIC: changed = 0 |
| WAN-01 | connect main site, acquired site and future sites securely, with segmentation and central management | Functional | Must | Configuration, Security | Requirement 2 | Design with service VPNs; one API call returns every edge's status (sandbox) |
| WAN-02 | add a new site without hand-configuring each router | Non-functional | Should | Configuration | Requirement 2 | Investigated: templates and onboarding |
| EXT-01 | publish selected applications to authorised external users through a DMZ, with no path to internal corporate, engineering or OT networks | Functional + security | Must | Security | Requirement 3 | Zone design, ordered rule table, NAT table (Investigated) |
| EXT-02 | inspect and log every external connection to hosted services | Non-functional | Must | Security, Fault | Requirement 3 | IPS policy and connection logging design |
| ACC-01 | apply the same identity-based access policy to users wherever they are | Functional | Should | Security | Requirement 4 | DNS-layer security and ZTNA rollout design (Investigated) |
| MON-06 | extend monitoring to new sites and to the controllers (APIC, SD-WAN Manager, FMC) | Functional | Should | Fault, Performance | Relationship to Phase 1 | Minion design; SD-WAN status via API (E5) |
| CON-03 | (Constraint) the consultancy's Cisco partnership is a commercial pressure; recommendations must rest on NEL's needs, cost and risk | Constraint | - | - | Part A briefing | Each Cisco option compared with an alternative |
| CON-04 | (Constraint) Cisco sandboxes are shared and restricted; keep tested and investigated results separate | Constraint | - | - | Technical Investigation section | Every finding labelled |
