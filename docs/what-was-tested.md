# What was tested

**Not yet run whole on a Linux host with KVM.** No build of ARTEX has finished under
this script, and ARTEX has not been started by it. What has been run, in December 2026:

- **The boundary, in a Linux kernel.** [`test/boundary.sh`](../test/boundary.sh) loads
  the table as the script writes it and sends packets at it, with a network namespace
  in the guest's place on `artex0`. It needs Docker. The original three configurations
  ran on a 7.0 kernel with nftables 1.0.9. The five configurations now cover
  a host that already forwards, one that forwards nothing, one whose iptables
  drops forwarded packets by default, and hosts with strict and loose reverse-path
  filtering.
  - An allow-list entry opens, and another port of the same host stays closed.
  - The host's own ports stay closed even on a listed address, and ping is dropped.
  - Only the host can start an ssh connection to the guest.
  - Transfers stay within the rate and both kinds of hourly budget.
  - Removing an entry blocks the next packet.
  - The build window opens DNS at the build servers and the public web. Private
    addresses stay blocked unless listed. Changing the list preserves the deadline.
  - With the table deleted, nothing is routed beyond the host.
  - `status` reports the live build window even if the rules file differs.
  - `down` removes the tap, table and sandbox rules, restores forwarding and
    `src_valid_mark`, and leaves unrelated rules at the same priority in place.
- **Command failures.** [`bash test/commands.sh`](../test/commands.sh) runs with
  temporary state and stand-ins for the guest, sudo, Docker and ssh. It checks
  build failures, incomplete connection tests, cold backup ordering, allow-list
  imports, deletion without a backup and remote restore cleanup. It ran under
  macOS Bash 3.2 and Ubuntu 24.04.
- **Backup and restore with PostgreSQL 16.** [`bash test/restore.sh`](../test/restore.sh)
  uses the guest scripts in a disposable container with sample files and a real
  database. It checks a round trip and reads the recovery copy back. It also
  checks that corrupt archives and failed dumps, file moves and database swaps
  leave the original rows and files intact. It substitutes local commands for
  Compose and sudo.
- **The guest's first boot, under emulation.** The same script with QEMU's `accel=kvm`
  swapped for `tcg`, in a container on a Mac: the pinned image and its checksum, the
  disk, the seed, cloud-init, the fixed address, ssh with the key and the host key
  made beforehand, the guest's resolver and Docker settings, the tunnel, `status`,
  `network-allow-list test`, the build window from inside the guest, the guest's packages and Docker
  from Ubuntu's archive, ARTEX's checkout at the pinned commit, `artex.env` into the
  guest's `.env`, PostgreSQL's image pulled, `down`, and a second `up` of the same
  guest.
- **`--host`.** With a stand-in for ssh that ran the far side on the same machine:
  the copy of the script, the settings that go along, arguments with spaces, and
  `status`. Under bash 3.2.

The [test workflow](../.github/workflows/test.yml) runs all three scripts.
KVM, interactive sudo, the full image build, ARTEX startup, the model profile,
backup and restore of a live ARTEX stack, firewalld and a real `--host` ssh tunnel
remain untested.

The archived Mac version was run for real, with a model and two agent tasks. Its
record is in [the archive](../archive/mac/docs/what-was-tested.md). None of it carries
over: the boundary here is a different mechanism.
