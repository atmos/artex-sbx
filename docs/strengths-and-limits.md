# Strengths and limits

This page says what it is built to do. [What was tested](what-was-tested.md) says
what has been run.

## How strong the boundary is

The boundary is one table in the host's kernel, on the only path the guest's packets
have. It costs sudo: for the tap, and for every change to what the kernel
enforces.

| | |
| --- | --- |
| What drops a packet | nftables in the host's kernel, per packet, on the tap |
| Holds however the guest is started | Only while the table is loaded. QEMU started by hand on the same tap is behind the same rules. The script loads the table before it makes the tap |
| Needs | sudo, for the tap and for every load of the table. QEMU itself runs as you |
| If its own parts go | Table gone: a routing rule keeps the guest's packets from being routed anywhere, but the host's own ports are then open to the guest. QEMU gone: the guest is gone |
| Built on | nftables, a tap device and KVM. All current, none deprecated |
| Record of drops | Counts in the kernel, by address and port, since the table was last loaded, and lines in the host's kernel log |
| The host's own services | Dropped by the same table, on any of the host's addresses |

## Limits

Limits of the allow-list:

- **It is global, not per task.** ARTEX's scope narrows it per task, but the panel,
  and anything that escapes a worker, can reach every entry, the model gateway
  included. Give ARTEX a gateway key that is good for one model only.
- **A name on a shared address reaches its neighbours.** If a site is behind a CDN,
  its entry opens the CDN's addresses, and so every site served from them. The kernel
  sees addresses, not names. Use an address where you can.
- **A name follows its DNS.** Whoever controls a name's DNS chooses what the entry
  opens the next time the list is applied, private addresses included.
- **The sending limits slow a leak. They do not stop one.** Something small, such as
  the gateway's key, is gone in the first packet at any rate.
- **TCP only, one port an entry.** No UDP, no ICMP, no IPv6. `ping` fails, `nmap` can
  only connect-scan, and ARTEX's DNS enrichment finds nothing.
- **Some ranges cannot be allow-listed.** 172.17.0.0/16 and 172.20.0.0/14 belong to
  Docker inside the guest, and 192.168.161.0/24 is kept for the tap.

Limits of the boundary:

- **Root on the host owns the boundary.** `nft flush ruleset`, a firewall service
  that reloads everything, or anyone with sudo can remove the table. The routing rule
  then stops the guest's packets from leaving the host, but the guest can reach the
  host's own ports until `up` runs again. `status` shows it in red when it can ask.
- **Another firewall on the host can also drop.** A packet has to pass every table.
  The script handles iptables rules that drop forwarded packets by default (Docker,
  ufw). It only warns about firewalld.
- **It turns IPv4 forwarding on** if the host had it off, for as long as the guest is
  up. The table drops everything forwarded that is not the guest's.
- **The connection log is not complete under load.** It has a top rate, so a guest that
  opens connections fast enough can keep some out of it. It has addresses and ports,
  not names or contents, and the host's journal decides how long it is kept. See
  [The connection log](commands.md#the-connection-log).
- **The sending limits are coarse.** Whole packets are counted, a budget is a bucket,
  and every load of the table starts the buckets full. See
  [Sending limits](commands.md#sending-limits).
- **x86_64 only.** A Linux host on arm64 is not built yet.
- **Changing the allow-list needs sudo each time.**
- **`state/seed.iso` holds the guest's ssh host key.** It is in a directory only you can
  read, like `ssh.key` beside it.

Limits of running ARTEX this way:

- **Agents cannot install anything while they run.** No package registry is
  reachable unless you allow-list it. What the worker image holds is what there is.
- **The build is not sealed.** During the build window the guest downloads from
  Ubuntu's archive, GitHub, Docker Hub, npm, PyPI and Playwright, as ARTEX's
  Dockerfiles say. ARTEX is pinned by commit. What its build downloads is pinned
  only as far as upstream pinned it.
- **Secrets are in plain text** in backups and in `state/artex.env`. Traffic to a
  model gateway at an `http://` address is plain too, key included.
- **Backups are whole copies.** Each one is made through a second copy in the guest.
- **The guest's clock is the host's at boot.** No NTP leaves the guest.
- **Stock v0.7.2, no local patches.**
