# D1 - Secure external hosting (Investigated, not tested)

FTD HA pair at the data-centre edge (replacing ASA FW1/FW2); FMC in management VLAN 30, out of the traffic path;
reverse proxy + WAF in the DMZ (VLAN 90); app tier = ACI Production EPG via a border-leaf L3Out.

| # | Source | Destination | Service | Action | Inspection and logging | Requirement |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | OUTSIDE, any | DMZ reverse proxy 172.16.90.10 | TCP 443 | Allow | IPS; log at connection end | EXT-01, EXT-02 |
| 2 | DMZ reverse proxy | Production EPG 10.20.40.0/24 | TCP 443 | Allow | IPS; log | EXT-01, DC-01 |
| 3 | DMZ, any | Inside (VLANs 10, 20, 40, 70), OT (VLAN 50), Mgmt (VLAN 30) | any | Block | Log | EXT-01 |
| 4 | Mgmt jump host (VLAN 30) | DMZ hosts | TCP 22 | Allow | Log | SEC-01 |
| 5 | Inside (VLANs 10, 40) | OUTSIDE | TCP 80, 443 | Allow | URL filtering, later SSE | ACC-01 |
| 6 | OT (VLAN 50) | Anything outside OT | any | Block | Log; named exceptions only, each with an owner | SEC-01 |
| 7 | Guest Wi-Fi (VLAN 60) | Inside, OT, Mgmt | any | Block | Log | SEC-01 |
| 8 | Default | | any | Block | Log | All |

NAT: static 203.0.113.10:443 (documentation placeholder for NEL's public IP) -> 172.16.90.10:443.
Change process: request -> design -> second-person review -> save in FMC -> preview -> deploy -> check connection events -> record.
