# What was tested

There are two kinds of evidence here.

**A real run.** ARTEX ran under this script, in the Lima guest, with a model served
from an inference server on the local network. Agents ran two tasks against a
self-hosted web application on the same network. The model's address and the
target's address were both on the allow-list. ARTEX's egress audit and the gate's log
agree on what happened:

- **One task reached its target, and only its target.** ARTEX's egress proxy allowed
  762 connections to the target, and the gate on the Mac recorded the same 762. The
  agent also tried five public hosts outside its scope, such as `api.github.com` and
  `www.cve.org`. The proxy denied each one, so they never got as far as the gate.
- **The other task reached nothing.** The proxy denied all 13 of its connections,
  including some to a port that was on the allow-list. Being on the allow-list is not
  enough: the task's scope must allow the address too.
- **The model was reachable.** The gate allowed every connection to the model's
  address, and nothing else on the local network was reached.

These numbers come from `logs --egress <task>` and `state/gate.log`.

**The checks below.** These were run on one Apple-silicon Mac with Lima 2.3.1, in
December 2026, with the output seen. No model was connected for them, so
they cover ARTEX's isolation and this script's boundary, not what an agent does.

- **Setup from nothing.** The image was fetched and its checksum matched. The guest
  was made and started under the profile. Packages and Docker were installed and the
  four images built through the build window. The gate closed afterwards (428
  connections allowed during the window, one cut when it shut).
- **Up.** `up` ended with `ARTEX is up.  http://127.0.0.1:8789` (8787 and 8788 were
  taken) and `ARTEX_SANDBOX=required`. `curl http://127.0.0.1:8789/api/health` on the
  Mac gave `200 {"ok":true}`. `status` showed the panel running, and the runner and
  PostgreSQL running and healthy.
- **The confinement.** The kernel reported the host agent confined. From the guest,
  as root, with a route forced out of Lima's card: `1.0.0.1:443`, an allow-listed
  address, and the Mac's loopback at ports 8787, 8789, 22 and 8722 were all blocked.
  Lima's resolver gave no answer. `ping 1.1.1.1` failed.
- **The gate.** Talking to the gate's socket directly from the guest: `1.1.1.1:443`,
  `127.0.0.1:8787` and a private address on the local network got
  `NO not-on-the-allow-list`. An allow-listed
  address got `OK`.
- **The allow-list test.** `network-allow-list test` reported an allow-listed
  address on the local network and `example.com:443` as `open`, and `1.1.1.1:443` as
  `blocked`, with the gate started from a
  terminal. Started from an app without local network permission, the LAN address was
  `blocked` ([limit 10](strengths-and-limits.md#limits)).
- **A task, through the runner's API.** A throwaway task got its own worker (uid
  10001, aarch64) and egress proxy. An allow-listed model gateway answered (401, since no
  key was sent) and `example.com` at its address answered 200. A scoped address off the allow-list, and
  another port of an allow-listed host, timed out. An address out of scope was refused
  by ARTEX's proxy. A direct connection without the proxy failed. Deleting the task
  left the worker container behind, and it was removed by label.
- **Logs.** `logs`, `logs --runner`, `logs --tasks`, `logs --egress`, `logs --denied`
  and `logs --gate`.
- **Policy changes.** Removing an entry cut a connection that was open through it
  within two seconds. A build window with four seconds left shut by itself.
- **The sending limits, on the gate alone.** The gate was run on the Mac by itself,
  with a test program in the guest's place and listeners on the Mac's loopback as the
  far end. Eight connections under a 100 kB/s rate sent 116 kB/s between them over six
  seconds, the first two seconds' allowance included. 3 MB came back through a
  rate-limited connection at once. An entry with a 300 kB budget was cut at 295 kB, its
  other connection with it, and new connections got `NO over-its-budget`. An entry
  with a budget of its own was held to that one. Lifting a budget let the entry
  through again within three seconds.
- **Backup and restore.** `backup`, `down`, `up` again, then `restore` of that backup
  into the same guest.

Not tested:

- The gate refusing a connection during an agent task. In the run above, ARTEX's
  proxy denied everything out of scope first, so nothing reached the gate to be
  refused. The gate's refusals were seen only in the checks without a model.
- The sending limits with the guest running: through the relay and ssh, during a
  build window, or during a task.
- ARTEX's recording proxy (port 8788).
- A backup loaded into a plain ARTEX install.
- `destroy --yes`, `psql`, `open` without `--print`, `logs -f`, `logs --worker` and
  `restart`.
- The guard against a guest started by hand with `limactl start`. It is written but
  not exercised, because exercising it opens the guest to the internet.
- A reboot of the Mac, sleep and wake with the guest up, and a second Lima instance
  running beside this one.
- Any attempt to break out of the guest or out of Seatbelt. The claim is only that
  the mechanisms were in force and refused what was tried above.
