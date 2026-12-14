# Why there is no Mac version

The Mac version was built first, and it worked: [What was tested](../archive/mac/docs/what-was-tested.md)
is a record of it. It is being retired anyway. From here on this project runs on a
Linux host only.

The reason is not that the Mac version leaked. It is that every part of its boundary
was a concession to what macOS lets an ordinary user do, and the concessions added up.
The largest is the network path.

## The network path

On the Mac, nothing in the kernel can be told "this guest may reach these addresses"
without root and a daemon. So the guest's network card was made to lead nowhere, and a
chain of programs carried each allowed connection out by hand.

One connection from the guest, on the Mac:

1. The packet follows the guest's default route into a small network namespace.
2. An nft rule there, a copy of the real policy, redirects it to a relay.
3. The relay, a Python program in the guest, accepts the connection and reads where
   it was going.
4. The relay asks for that address and port down a unix socket, which an ssh
   connection carries to the Mac.
5. The gate, a Python program on the Mac, checks its policy and opens a second TCP
   connection from the Mac.
6. The relay and the gate copy bytes between the two connections until one closes.

The same connection on Linux:

1. The packet arrives on the guest's tap device.
2. The host's kernel finds the address and port in an nft set, and forwards it.

| | Mac | Linux |
| --- | --- | --- |
| What decides | A Python program, run as you | The host's kernel |
| What carries the bytes | A relay, an ssh connection and the gate | The kernel's own forwarding |
| TCP connections per connection | Two, joined in the middle | One, end to end |
| Copies of the policy | Two: the gate's, and the relay's nft rules | One |
| Takes part inside the guest | A relay, a namespace, firewall rules, a unit | Nothing |
| A new entry takes effect | The gate rereads its file. The relay syncs every two seconds | One atomic table swap |

What the chain cost:

- **A dead address looks open.** The relay accepts a connection before the gate has
  reached the far end, then closes it. A connect scan of an allow-listed host that is
  down reports the port open. ARTEX is a scanning tool, so this is a wrong answer
  about the very thing it is asked.
- **The connection the target sees is not the one the tool made.** It ends at the
  relay and starts again at the gate. Resets, timeouts and half-closes are the
  gate's, not the tool's.
- **TCP is all there can be.** The gate carries byte streams. UDP, ICMP and IPv6 are
  not left out by a rule that could be changed. There is nothing to carry them.
  `ping` fails, `nmap` can only connect-scan, and ARTEX's DNS enrichment finds
  nothing. The Linux table also allows one address and one TCP port per entry today,
  but there it is a line in a table.
- **Part of the record is the guest's word.** The gate logs what it was asked for.
  What was dropped before reaching it is counted by the relay, inside the guest, and
  passed along.
- **The sending limits live in a program's memory.** The gate counts each byte and
  keeps the hourly budgets itself. Restarting the gate forgets them.
- **The guest has parts that must be kept working.** They are plumbing, not the
  boundary, and breaking them gains the guest nothing. They are still four things to
  install, sync and explain.
- **macOS decides whether the gate may reach your LAN.** Local-network permission is
  granted per app, and the gate inherits it from whatever started it. Started from the
  wrong app, public addresses work and LAN addresses fail.

On Linux none of this exists. The guest sends packets at its default route, as it
would on any network, and the kernel forwards them or drops them. Nothing inside the
guest takes part in the decision. A refused connection behaves like a firewall,
because it is one.

## The boundary itself

- **It belongs to a process, not to the guest.** On the Mac the confinement is a
  Seatbelt profile on Lima's host agent. It holds only when this script starts the
  guest. `limactl start` by hand gives the guest the whole internet and your LAN. The
  script can detect that. Nothing prevents it. On Linux the rules belong to the tap
  device, and a guest on that tap meets them however it was started.
- **It is built on `sandbox-exec`.** Apple has marked it deprecated for years and
  still ships it. A macOS update could remove it, and `up` would then refuse to start.
- **Everything that enforces it runs as you.** The gate, its policy file and the
  Seatbelt profile are your own files and processes. Anything running as you on the
  Mac can edit the policy or stop the gate. On Linux the table is loaded with sudo and
  lives in the kernel.
- **The honest fix on a Mac was never built.** Filtering in the Mac's kernel means a
  vmnet network with pf rules on its bridge: a root daemon, an anchor in
  `/etc/pf.conf`, a launch daemon to load it at boot, and sudo for every allow-list
  change. That is more machinery than the whole Linux version, to arrive at what Linux
  does with one tap and one table.

## Smaller concessions

- **Lima.** The Mac needs a virtual machine manager downloaded into the state folder,
  and its ssh settings do not check the guest's host key. On Linux the script runs
  QEMU itself and makes the guest's host key before first boot.
- **arm64.** Three of ARTEX's Dockerfiles default to amd64, so the Mac build passes an
  argument to get working arm64 images. The Linux version is x86_64, which is what
  ARTEX assumes.
- **Sleep.** No NTP leaves the guest, and a laptop that sleeps makes its clock drift
  faster.

## What Linux costs

- **sudo.** Making the tap and loading the table need root, and so does every
  allow-list change. The Mac version ran entirely as you, and that was its one real advantage. It was also the cause of
  everything above.
- **A Linux host.** It needs KVM, and only x86_64 is built so far. If your work
  machine is a Mac, ARTEX now runs somewhere else.

## Where the Mac version is

In [archive/mac](../archive/mac/README.md), as it was when work on it stopped: the
script, its documents and its two animated scenes. It is not maintained. How it worked
is in [How it works](../archive/mac/docs/how-it-works.md), and its limits are in
[Strengths and limits](../archive/mac/docs/strengths-and-limits.md).
