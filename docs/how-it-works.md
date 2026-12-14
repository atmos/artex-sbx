# How it works

```
 this Linux host                                             the guest (QEMU/KVM, own kernel, own Docker)
┌────────────────────────────────────────────────┐          ┌──────────────────────────────────────┐
│ the kernel: table inet artex_sandbox           │   tap    │ eth0 192.168.161.1: the only card,   │
│   set allowed { 192.168.1.20 . 4000 }     ◀────┼─ artex0 ─┼─  and the default route              │
│   in the set: forwarded. Anything else: dropped│          │                                      │
│   meant for this host itself: dropped too      │          │ docker compose (ARTEX's own file)    │
│                                                │          │   artex  127.0.0.1:8787 8788         │
│ http://127.0.0.1:8787 (or the next free pair) ─┼─ ssh -L ─┼▶  postgres, artex-runner             │
│ state/allow-list, state/artex.env,             │          │   per task: worker + egress proxy    │
│ state/guest.nft                                │          └──────────────────────────────────────┘
└────────────────────────────────────────────────┘
```

A connection has to pass two layers:

1. **ARTEX's own, inside the guest.** Each task has a worker container and an egress
   proxy, and the proxy lets through that task's scope only.
2. **The allow-list, in the host's kernel, around everything.** Each entry is one
   host and one TCP port. Everything else is dropped.

### What enforces the allow-list

Nothing inside the guest makes the decision.

**The guest has one network card, and it is a tap on the host.** QEMU runs the guest
as you, with KVM. Its only card is the tap device `artex0`. Every packet the guest
sends arrives in the host's kernel on that device and nowhere else. Nothing of the
host is mounted in the guest.

**The host's kernel decides.** The script writes `state/guest.nft` from the allow-list
and loads it with `sudo nft -f`. It is one table, `inet artex_sandbox`:

- A packet from the tap to an address and TCP port in the set `allowed` is forwarded,
  and leaves with the host's own address (masquerade).
- Anything else from the tap is dropped: other ports, UDP, ICMP, IPv6, and packets
  meant for the host itself, such as its ssh server. Even a listed name that resolves
  to the host cannot open a host service. The one exception is the answers to the
  host's own ssh connection into the guest.
- Nothing outside starts a connection to the guest. Only answers come back.

Root in the guest cannot change any of this: the rules are in another machine's
kernel. There is no gate, no relay and no copy of the policy in the guest. The guest
sends packets at its default route, as it would on any network.

Loading the table replaces the old one in one step. When you remove an entry, what the
guest sends there is dropped from the next packet on.

**The table comes before the tap.** `up` loads the rules and then makes the tap, so
the tap never exists without them. It also adds one routing rule: a packet from the
tap that the table has not marked is not routed. If the table is ever gone while the
guest runs (`nft flush ruleset`, a firewall service restarting), the guest's packets
go nowhere beyond the host. `status` checks for the table when it can use sudo without
asking.

**What it changes on the host.** If the host forwards no packets, the script turns
IPv4 forwarding on while the guest is up, and the table then drops everything
forwarded that is not the guest's, so the host forwards nothing it did not before.
`down` turns it off again. If the host's own iptables rules drop forwarded packets by
default, as Docker's do, the script adds two rules there that hand the tap's packets
on. The table still decides: a drop in any table is final.

**The sending limits are in the same table.** See
[Sending limits](commands.md#sending-limits).

### Names

When the allow-list is applied, each name on it is looked up on the host. Every address
it has at that moment is put in the set, and the name is pinned to those addresses in
the guest's `/etc/hosts`. Containers ask the guest's resolver, which knows the pinned
names and no others. No DNS leaves the guest outside a build window.
`network-allow-list apply` and every `up` look the names up again.

## Another machine

`--host <name>` changes where the commands run, not what they do. The script copies
itself to the named machine and runs there over ssh. For `up`, `open` and `restore` it
then opens a second ssh connection that forwards two loopback ports on this machine to
the two on that one, which in turn lead into the guest. The web UI is not opened to
either machine's network.
