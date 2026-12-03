"""E2: NETCONF. 'caps' = capabilities + the device's own YANG model; 'edit' = get-config, edit-config, get-config.
Usage: python netconf_read.py caps | edit"""
import os, sys
from ncclient import manager

LOOP = os.environ.get("LOOP_ID", "77")
NS = "urn:ietf:params:xml:ns:yang:ietf-interfaces"
FILTER = f'<interfaces xmlns="{NS}"><interface><name>Loopback{LOOP}</name></interface></interfaces>'
CHANGE = f"""<config><interfaces xmlns="{NS}"><interface><name>Loopback{LOOP}</name>
<description>NEL CFG-02 - description changed by NETCONF</description></interface></interfaces></config>"""
step = sys.argv[1] if len(sys.argv) > 1 else "caps"

with manager.connect(host=os.environ["IOSXE_HOST"], port=830, username=os.environ["IOSXE_USER"],
                     password=os.environ["IOSXE_PASS"], hostkey_verify=False,
                     device_params={"name": "iosxe"}, timeout=30) as m:
    if step == "caps":
        caps = list(m.server_capabilities)
        print(f"Capabilities advertised: {len(caps)}")
        for c in caps:
            if c.startswith("urn:ietf:params:netconf:capability:"):
                print("  ", c.split("?")[0])
        for mod in ("ietf-interfaces", "ietf-yang-types"):
            with open(f"{mod}.yang", "w") as f:
                f.write(m.get_schema(mod).data)   # the model exactly as this device implements it
            print(f"Saved {mod}.yang from the device")
    else:   # run only after 'restconf_change.py put' has created the loopback
        print("\n== get-config (before)\n", m.get_config("running", filter=("subtree", FILTER)).data_xml)
        print("\n== edit-config\n", m.edit_config(target="running", config=CHANGE))
        print("\n== get-config (after)\n", m.get_config("running", filter=("subtree", FILTER)).data_xml)
