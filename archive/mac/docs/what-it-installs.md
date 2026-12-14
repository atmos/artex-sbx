# What it installs

| Where | What |
| --- | --- |
| `~/.lima/artex-sandbox-mac/` | The Lima instance: the guest's disk and Lima's files for it |
| `~/.lima/_config/` | Lima's own ssh key, made by Lima at first use and shared with any other Lima instance |
| `state/` | Everything else: `allow-list`, `artex.env`, `sandbox.sb`, `gate.py`, `gate.policy`, `gate.log`, `lima.yaml`, `cache/` (the pinned Ubuntu image), `backups/`, and `lima/` when the script downloaded Lima itself (about 110 MB) |
| Processes, while up | Four kinds, all running as you: Lima's host agent (confined), the VM, the gate (`python3 state/gate.py`) and one `ssh` holding the tunnel |
| Loopback ports | 8722 for ssh to the guest, and the web pair |

`destroy --yes` removes the instance, the gate and the image. It keeps the allow-list,
`artex.env`, backups and logs. Lima itself (`brew uninstall lima`, or
`state/lima/` if the script downloaded it) and `~/.lima/_config` are left alone.

Nothing starts at login or at boot. After the Mac restarts, the guest is off until
you run `up`.
