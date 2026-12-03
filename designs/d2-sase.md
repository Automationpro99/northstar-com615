# D2 - Secure workforce access, SASE/SSE (Investigated, not tested)

| Criterion | Current VPN and perimeter | SSE with ZTNA (proposed) |
| --- | --- | --- |
| Trust model | Inside the VPN = trusted network access | Per-application access, checked each session (NIST SP 800-207) |
| After a stolen login | Broad: whole subnets reachable | Limited to the apps granted |
| Where policy lives | Firewall at the main site | One cloud policy for every location |
| DNS and web protection off-site | Only when tunnelled | DNS-layer security and secure web gateway for every user |
| OT devices | n/a | Poor fit: no agent, so OT stays on-site |
| New dependencies | VPN concentrator capacity | Identity provider, cloud service, endpoint client |
| Cost model | Hardware plus licences | Per-user subscription |

Rollout: (1) DNS-layer security at every site + roaming client; (2) SWG and CASB; (3) ZTNA pilot for one group; (4) retire full-tunnel VPN for that group.
SD-WAN keeps site-to-site and data-centre traffic; edges send internet-bound traffic to the SSE cloud.
