# Installing

You need an x86_64 machine with KVM, and sudo. These packages:

```sh
# Debian, Ubuntu
sudo apt install qemu-system-x86 qemu-utils nftables iproute2 openssh-client curl genisoimage
# Fedora
sudo dnf install qemu-system-x86-core qemu-img nftables iproute openssh-clients curl genisoimage
```

You must be allowed to use `/dev/kvm`. On most systems that means being in the `kvm`
group: `sudo usermod -aG kvm $USER`, then log in again. `up` says which of these is
missing, and for `/dev/kvm` which reason it is: no device (virtualization off in the
firmware, or the module not loaded), not in the group that owns it, or in the group
but in a login that began before. That last one catches a shared ssh connection too:
`ssh -O exit <host>` closes it. With Ansible:

```yaml
- ansible.builtin.user: { name: "{{ ansible_user_id }}", groups: [kvm], append: true }
  become: true
- ansible.builtin.meta: reset_connection
```

## On VMware

The script does not run on VMware itself. It runs in an x86_64 Linux virtual machine
that VMware runs, and that machine is the host: install the packages above in it. It
has `/dev/kvm` only when nested virtualization is on for it. Shut it down, turn the
setting on, and start it again:

- **Workstation:** Settings > Processors > Virtualize Intel VT-x/EPT or AMD-V/RVI.
- **Fusion, on an Intel Mac:** Settings > Processors & Memory > Advanced options >
  Enable hypervisor applications in this virtual machine.
- **ESXi:** Edit Settings > CPU > Expose hardware assisted virtualization to the
  guest OS.
- **Any of them:** `vhv.enable = "TRUE"` in the machine's `.vmx` file.

`up` names these settings when `/dev/kvm` is missing for this reason. The guest gets
6 processors and 24 GB when the machine has 6 and 32 GB, and otherwise all its
processors and half its memory: see [settings](settings.md). Its disk is 36 GB, so
leave room for that beside the machine's own system. From your own machine, `--host`
runs the commands in it: see below.

Two cases do not work:

- **Fusion on an Apple silicon Mac.** It runs arm64 guests only, and this is x86_64
  only.
- **Workstation on Windows with Hyper-V or Memory Integrity on.** Workstation then
  says VT-x is not supported on this platform. Turn both off and restart Windows.

This has not been run on VMware yet.

## The script

Install the script into `~/.local/bin`. It is one file, and this needs no git. It
downloads the script and its checksum, stops if they don't match, and installs it:

```sh
cd "$(mktemp -d)"
curl -fLO https://github.com/atmos/artex-sbx/releases/latest/download/artex-sbx
curl -fLO https://github.com/atmos/artex-sbx/releases/latest/download/artex-sbx.sha256
if command -v sha256sum >/dev/null; then sha256sum -c artex-sbx.sha256
else shasum -a 256 -c artex-sbx.sha256; fi &&
  mkdir -p ~/.local/bin && install -m 755 artex-sbx ~/.local/bin/artex-sbx
```

To upgrade, take a backup with the old script, then run the same install commands.
Your state directory stays in place. If the pinned ARTEX commit changed, the next
`artex-sbx up` stops ARTEX and its tasks and rebuilds all four images in the guest.

[ARTEX v0.7.3](https://github.com/BaaRai/ARTEX/releases/tag/v0.7.3) turns on
traffic capture and automatic traffic binding by default. Check System Settings
and the retention window before running tasks. Captures take space on the guest
disk and go into backups. The recording proxy on port 8788 now requires
authentication by default.

`artex-sbx version` says which one you have. From a clone, a symlink works too:
`ln -s "$PWD/bin/artex-sbx" ~/.local/bin/artex-sbx`. If `~/.local/bin` is not on your
PATH, add it in your shell's profile.

## Where sudo is asked for

The script runs as you, and asks for sudo at these steps: making
the tap and loading the rules (`up`, `setup`), every allow-list change while the
guest is up, `network-allow-list show`, `logs --denied`,
`logs --connections`, and removing the tap and the
rules (`down`, `destroy`). Each step says `sudo:` before it runs. Nothing is installed
as root and nothing is left to start at boot.

## Another machine, over ssh

`artex-sbx --host <name> <command>` runs any command on another machine. `<name>` is
whatever you would give ssh: a host name, `user@host`, or a `Host` from your
`~/.ssh/config`. You can set `ARTEX_SBX_HOST` instead of typing `--host` each time.

Install the packages above on the remote Linux host. On your local machine, you
only need the script and ssh. Each time you run a command, the script updates
`~/.cache/artex-sbx/artex-sbx` on the remote host if the copy there differs,
then runs it. The state directory, the guest and the firewall are on the remote host.
Your local machine keeps two ssh control sockets and the tunnel's ports in `state/hosts/`.

Run it from a terminal. If sudo on the far machine needs a password, it asks for it
there, through ssh.
