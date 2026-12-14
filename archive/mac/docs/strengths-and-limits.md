# Strengths and limits

## How strong the boundary is

The boundary is the confined host agent and the gate. Both run as you, with no sudo.

| | |
| --- | --- |
| What refuses a connection | Seatbelt in the Mac's kernel, per connection of one process. Then the gate, a user program |
| Holds however the guest is started | **No. Only when this script starts the guest.** `limactl start artex-sandbox-mac` by hand gives the guest Lima's normal network: the whole internet and your LAN. `up` and `status` detect this. Nothing prevents it |
| Needs | Nothing. It runs as you |
| If its own parts crash | Gate gone: the guest reaches nothing. Host agent gone: the guest is gone |
| Built on | `sandbox-exec`, which Apple marks deprecated but still uses for its own daemons |
| Record of refusals | `state/gate.log`: what the gate refused, and what the guest's relay says it dropped. The second is the guest's word. Anything sent at Lima's card is dropped unrecorded |
| The Mac's own loopback services | Refused twice, by Lima's setting and by the profile. The guest's ssh port is the exception |

A stronger boundary would filter packets in the host's kernel, on the only path the
guest's packets have. On macOS that is a vmnet network with pf rules on its bridge. It
needs sudo to install a root daemon, an anchor in `/etc/pf.conf`, a launch daemon to
load it at boot, and sudo again for every allow-list change. It was not built.

Two smaller points. The guest is arm64, so ARTEX's images are built for arm64.
And Lima's ssh settings do not check the guest's host key, which matters little on a
loopback port.

## Limits

Limits of the allow-list:

1. **It is global, not per task.** ARTEX's scope narrows it per task, but the panel,
   and anything that escapes a worker, can reach every entry, the model gateway
   included. Give ARTEX a gateway key that is good for one model only.
2. **A name on a shared address reaches its neighbours.** If a site is behind a CDN,
   its entry opens the CDN's addresses, and so every site served from them. The gate
   sees addresses, not names. Use an address where you can.
3. **A name follows its DNS.** Whoever controls a name's DNS chooses what the entry
   opens the next time the list is applied, private addresses included.
4. **The sending limits slow a leak. They do not stop one.** Something small, such as
   the gateway's key, is gone in the first packet at any rate. At the defaults a guest
   can still send 200 MB an hour to each entry. And an hourly count is kept in the
   gate's memory: `gate restart` forgets it.
5. **TCP only.** No UDP, no ICMP, no IPv6. `ping` fails, `nmap` can only connect-scan,
   and ARTEX's DNS enrichment finds nothing.
6. **An allow-listed address that is down looks open for a moment.** The relay accepts
   the connection before the gate has reached the far end, then closes it. A connect
   scan of an allow-listed but dead address reports it open. Addresses off the allow-list
   time out.
7. **Some ranges cannot be allow-listed.** 172.17.0.0/16 and 172.20.0.0/14 belong to
   Docker inside the guest. 192.168.5.0/24 and 192.168.161.0/30 belong to Lima and
   the relay.

Limits of the Mac boundary:

8. **Start the guest only with this script.** The confinement belongs to the process
   that `up` starts, not to the guest. `limactl start`, or any other tool that drives
   Lima, opens the guest to the internet and your LAN. `status` then says
   `NOT confined` in red, and `up` stops such a guest before going on.
9. **The gate and the profile are your own files and processes.** Anything running as
   you on the Mac can edit `state/allow-list` or `state/gate.policy`, or stop the gate.
   The guest cannot.
10. **macOS decides, per app, who may reach the local network.** The gate inherits that
   permission from whatever started it. Started from Terminal, it reaches 10.x and
   192.168.x addresses. Started from an app without the permission, public addresses
   work and LAN addresses fail. `network-allow-list test` then shows them `blocked`,
   and `logs --gate` shows a `fail` line. Run `gate restart` from a terminal that has
   the permission.
11. **`sandbox-exec` is deprecated.** Apple has said so for years and still ships it.
    If a macOS update removes it, `up` refuses to start the guest. It does not fall
    back to running Lima unconfined.

Limits of running ARTEX this way:

12. **Agents cannot install anything while they run.** No package registry is
    reachable unless you allow-list it. What the worker image holds is what there is.
13. **The build is not sealed.** During the build window the guest downloads from
    Ubuntu's archive, GitHub, Docker Hub, npm, PyPI and Playwright, as ARTEX's
    Dockerfiles say. ARTEX is pinned by commit. What its build downloads is pinned
    only as far as upstream pinned it.
14. **Secrets are in plain text** in backups and in `state/artex.env`. Traffic to a
    model gateway at an `http://` address is plain too, key included.
15. **Backups are whole copies.** Each one is made through a second copy in the guest
    and a third on the Mac. That is fine while `data/` is small and slow once task
    workspaces and traffic captures run to gigabytes.
16. **The clock drifts.** No NTP leaves the guest, and a Mac that sleeps makes it
    worse.
17. **ARTEX's proxy takes scope by address.** A task reached `example.com` when the
    scope named the address it resolves to and the request went to that address. By
    name alone, ARTEX's proxy refused it in this test.
18. **ARTEX prints one warning at start:** `EGRESS ENFORCEMENT IS OFF`. That refers
    to its optional egress-guard overlay, which the stock stack does not turn on.
    Isolation is still required and in force. The allow-list does what that guard
    would.
19. **The arm64 build needs one argument.** Three of ARTEX's Dockerfiles default
    `TARGETARCH` to `amd64`, which on an arm64 builder gives arm64 images holding
    amd64 programs. The script passes `--build-arg TARGETARCH=arm64`. No source is
    patched.
20. **Stock v0.7.1, no local patches.**
