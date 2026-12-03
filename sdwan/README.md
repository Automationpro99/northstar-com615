# E5 - SD-WAN Manager, read-only (Sandbox-tested)
Run from the project root with the venv active:
```bash
bash sdwan/e5_run.sh     # asks for the sandbox login; inventory, OMP/BFD counters, wrong-login test
```
Evidence: E5-01 inventory and device JSON, E5-02 refused login. The script sends no POST except the login.
Never change templates, policies or devices in the shared sandbox.
