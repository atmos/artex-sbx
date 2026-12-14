# What was tested

**Not yet run whole on a Linux host with KVM.** No build of ARTEX has finished under
this script, and ARTEX has not been started by it. What has been run, in December 2026:

- **The boundary, in a Linux kernel.** [`test/boundary.sh`](../test/boundary.sh) loads
  the table as the script writes it and sends packets at it, with a network namespace
  in the guest's place on `artex0`. It needs only Docker, and `.github/workflows/test.yml` runs it when the script changes.
  It was run on a 7.0 kernel with nftables 1.0.9, as three kinds of host: one that
  forwards already, one that forwards nothing, and one whose iptables drops forwarded
  packets by default. On each:
  - an allow-list entry opens, and another port of the same host does not;
  - the host's own ports are dropped on every one of its addresses, and so is ping;
  - nothing from outside opens a connection to the guest, and the host's ssh does;
  - the rate and both kinds of hourly budget hold a transfer to what they say;
  - a removed entry is dropped from the next packet;
  - the build window opens DNS at the build servers and the public web, and nothing
    private or on the host. An allow-list change while it is open leaves it open;
  - with the table deleted, nothing is routed beyond the host;
  - `down` leaves no tap, no table, no routing rule and no iptables rule, and
    forwarding as it was.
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

Not tested: KVM itself, sudo asking for a password, the build of ARTEX's four images,
ARTEX starting, the model profile, backup and restore, firewalld, and `--host` over a
real ssh connection with its tunnel.

The archived Mac version was run for real, with a model and two agent tasks. Its
record is in [the archive](../archive/mac/docs/what-was-tested.md). None of it carries
over: the boundary here is a different mechanism.
