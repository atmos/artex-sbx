# How it works

```
 this Mac                                                    the guest (own kernel, own Docker)
┌────────────────────────────────────────────────┐          ┌──────────────────────────────────────┐
│ limactl hostagent, under a Seatbelt profile:   │  eth0    │ Lima's network: ssh from the Mac in, │
│   no outbound connection, no name lookup  ─────┼──────────┼─  nothing out                        │
│                                                │          │                                      │
│ the gate (state/gate.py, a unix socket)        │  ssh -R  │ default route ─▶ gate0 ─▶ relay      │
│   state/gate.policy: the allow-list or refused◀┼──────────┼─  "CONNECT 192.168.1.20:4000"        │
│                                                │          │ docker compose (ARTEX's own file)    │
│ http://127.0.0.1:8787 (or the next free pair) ─┼─ ssh -L ─┼▶  artex  127.0.0.1:8787 8788         │
│ state/allow-list, state/artex.env              │          │   postgres, artex-runner             │
└────────────────────────────────────────────────┘          │   per task: worker + egress proxy    │
                                                            └──────────────────────────────────────┘
```

A connection has to pass two layers:

1. **ARTEX's own, inside the guest.** Each task has a worker container and an egress
   proxy, and the proxy lets through that task's scope only.
2. **The allow-list, on the Mac, around everything.** Each entry is one host and one
   TCP port. Everything else is refused.

### What enforces the allow-list

Nothing inside the guest makes the decision. Two things on the Mac do.

**The guest's network card leads nowhere.** Under Lima's `vz` driver, the guest's
network card is a file handle inside one Mac process, Lima's host agent. Anything the
guest sends, that process would have to send on. The script starts it with
`sandbox-exec` under the profile in `state/sandbox.sb`, which denies it all outbound
connections and all name lookups. There is one exception: the loopback port that Lima
forwards to the guest's own ssh server. The Mac's kernel enforces this, so root in the
guest cannot change it. Lima's `hostLoopback: false` setting is turned on as well.

`up` and `status` ask the kernel whether the running host agent is confined. If `up`
finds a guest running unconfined, it stops it first.

**The gate is the only way out.** The gate is a small Python program on the Mac
(`state/gate.py`, written out by the script) that listens on a unix socket. The script
opens an ssh connection to the guest and hands the guest that socket. The guest asks
the gate for one connection at a time, by address and port. The gate makes the
connection only if `state/gate.policy` allows it. When you remove an entry, its open
connections are cut within a second.

**The gate also limits what leaves.** Every byte the guest sends passes through the
gate, which counts it and holds it to a rate over all connections and to an hourly
budget for each address and port ([Sending limits](commands.md#sending-limits)). The
limits are in the same policy file, so the guest cannot change them.

### Inside the guest

The guest's default route leads to a small relay. The relay keeps a copy of the
gate's policy as firewall rules. A TCP connection to an allowed address goes to the
relay, which asks the gate for it. Anything else is dropped without an answer, so a
refused port times out as it would behind a firewall. The relay reports what it
dropped to the gate's log.

The relay is plumbing, not the boundary. Root in the guest can break it, rewrite its
copy of the policy or talk to the gate directly, and gains nothing. The gate still
decides by its own policy, and without the relay the guest reaches less, not more.
Traffic passes Docker's own forwarding rules first, so ARTEX's per-task networks work
as they do on a real network card.

### Names

When the allow-list is applied, each name on it is looked up on the Mac. Every address
it has at that moment is allowed, and the name is pinned to those addresses in the
guest's `/etc/hosts`. Containers ask the guest's resolver, which knows the pinned
names and no others. `network-allow-list apply` and every `up` look the names up again.
