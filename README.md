# artex-sbx

One bash script that runs [ARTEX](https://github.com/BaaRai/ARTEX) v0.7.1 in a virtual
machine on a Linux host. It does three things for you:

- It lets the machine reach only the addresses on an allow-list you keep. The host's
  kernel enforces it, with nftables.
- It backs up ARTEX's data to one file.
- It restores that file on another machine, so your work can move with you.

ARTEX does not need this script. ARTEX needs Docker and a model. Isolating it all
in a network sandbox is all you really need.

## Where this stands

**The script has not yet been run whole on a Linux host with KVM.** Its firewall has
been loaded in a Linux kernel and tried packet by packet (`test/boundary.sh`, which
needs only Docker), and the guest's first boot has been run under emulation. ARTEX's
build, and ARTEX itself, have not been run under it.
[What was tested](docs/what-was-tested.md) has the list. Expect the first real run to
find things.

There is no Mac version: [here is why](docs/why-no-mac.md). The one that existed is
[archived as it was](archive/mac/README.md). It worked, and it is not maintained.

## Getting started

On an x86_64 Linux machine with KVM and sudo, [install the script](docs/installing.md),
then:

```sh
artex-sbx up
```

The first `up` makes the tap and loads the firewall (it asks for sudo), creates the
guest, builds ARTEX, starts it and prints its address and a setup token. At that point
the allow-list is empty, so ARTEX can reach nothing, its model included.

Tell it where the model is: edit `artex.env` in the state folder
(`~/.local/state/artex-sbx`), add the model's address to the allow-list, and restart.

```sh
artex-sbx network-allow-list add http://192.168.1.20:4000 llm-gateway
artex-sbx restart
```

Add each target you want to test the same way. A target must also be in the scope of
the task that uses it.

### From another machine

`--host` takes any name ssh accepts, runs the command on that Linux machine and brings
the web UI back to the loopback of the machine you typed on. This much works from a
Mac too:

```sh
artex-sbx --host linux-box up
artex-sbx --host linux-box network-allow-list add http://192.168.1.20:4000 llm-gateway
```

## How it works

The guest is a QEMU/KVM machine with its own kernel, its own Docker and no folder of
the host mounted in it. Its one network card is a tap device on the host. Whatever
arrives on that tap meets one nftables table in the host's kernel: an address and
port on the allow-list goes on, and anything else is dropped, whether it was meant for
the network or for the host itself. Nothing inside the guest takes part in the
decision.

An allow-list entry is one host and one TCP port. A target must be on the allow-list
and also in the scope of the ARTEX task that uses it.

The design as three animated scenes:
[the first up](https://atmos.org/artex-sbx/motion/up-linux.html),
[the allow-list and a restart](https://atmos.org/artex-sbx/motion/allow-list-linux.html)
and [a target and a task](https://atmos.org/artex-sbx/motion/target-linux.html).

## More

- [Installing](docs/installing.md)
- [How it works](docs/how-it-works.md)
- [Commands](docs/commands.md)
- [Settings](docs/settings.md)
- [What it installs](docs/what-it-installs.md)
- [Strengths and limits](docs/strengths-and-limits.md)
- [What was tested](docs/what-was-tested.md)
- [Why there is no Mac version](docs/why-no-mac.md)
