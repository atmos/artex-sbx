# What it installs

| Where | What |
| --- | --- |
| `state/` | Everything it keeps: `allow-list`, `artex.env`, `guest.nft` (the rules), `guest.qcow2` (the guest's disk), `seed.iso` (its first-boot settings), `ssh.key` and `ssh.known` (the key for the guest, and the guest's host key), `qemu.pid`, `qemu.log`, `console.log`, `cache/` (the pinned Ubuntu image) and `backups/` |
| The kernel, while up | The tap `artex0` with 192.168.161.2/30, `table inet artex_sandbox`, and one routing rule (`ip rule`, preference 161) |
| The kernel, if it applies | IPv4 forwarding turned on, when the host had it off. Two `iptables` rules in `FORWARD` marked `artex-sbx`, when the host's own rules drop forwarded packets by default |
| Processes, while up | Two, running as you: QEMU, and one `ssh` holding the tunnel |
| Loopback ports | The web pair |
| With `--host`, on the machine you type on | `state/hosts/`: two ssh control sockets and a file with the tunnel's ports. On the far machine, also `~/.cache/artex-sbx/artex-sbx`, a copy of the script |

`down` removes the tap, the table, the routing rule and the `iptables` rules, and
turns forwarding off again if the script turned it on. `destroy --yes` also removes
the disk, the seed, the keys, the rules file and the image. It keeps the allow-list,
`artex.env`, backups and logs.

Nothing is installed as root, and nothing starts at boot. After the host restarts, the
tap and the table are gone and the guest is off until you run `up`.
