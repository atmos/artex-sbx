# artex-sbx

**Run ARTEX in a box it can't reach out of, unless you say so.**

[ARTEX](https://github.com/BaaRai/ARTEX) is an autonomous penetration-testing agent.
It plans an attack, runs real tools and makes its own network connections. That's what
makes it useful. It's also why you might not want it loose on your machine, next to
your files, your home or office network, and the hosts behind your VPN.

artex-sbx is one bash script that runs ARTEX in its own virtual machine on a Linux
host. ARTEX can then talk only to the places you list.

## What you get

- **A wall around ARTEX.** It runs in its own virtual machine, with its own kernel and
  its own Docker. None of your folders are shared with it.
- **You decide where it can go.** Every connection out of the VM passes a firewall in
  your host's kernel. Only the addresses on your allow-list get through. Everything else
  is dropped: the public internet, your local network, your VPN, and your own machine.
- **ARTEX can't open the door itself.** Changing the firewall takes sudo on the host, and
  nothing inside the VM takes part in the decision.
- **Your work fits in one file.** `backup` writes everything to a single file, and
  `restore` brings it back on this machine or another one.
- **Nothing runs behind your back.** Nothing starts at login or at boot. The VM stays
  off until you run `artex-sbx up`.

| Can ARTEX reach… | |
| --- | --- |
| Your files, repos and keys | No, no folder is shared |
| Services on your own machine | No |
| Your home or office network, or hosts behind your VPN | Only the ones you allow-list |
| The public internet | Only the hosts you allow-list |
| Your model, e.g. a LiteLLM gateway | Yes, once you allow-list it |
| The target you're testing | Yes, once it's on the allow-list and in the task's scope |

> [!NOTE]
> **This is new.** The firewall has been loaded into a real Linux kernel and tested
> packet by packet, and the VM's first boot has been tested under emulation. But the whole script
> hasn't yet run end to end on a Linux machine with KVM, so expect your first run to
> turn up a few problems. [What was tested](docs/what-was-tested.md) has the details.

## Quick start

You'll need:

- an x86_64 Linux machine with KVM and sudo,
- room for the VM: by default 24 GB of memory, 6 cores and 36 GB of disk. It takes less
  memory and fewer cores on a smaller machine.
- a model ARTEX can use, such as an OpenAI-compatible server or gateway on your
  network.

**1. Install the script.** It's one file. This downloads it, checks it against the
release's checksum and puts it in `~/.local/bin`. [Installing](docs/installing.md)
lists the packages it needs.

```sh
cd "$(mktemp -d)"
curl -fLO https://github.com/atmos/artex-sbx/releases/latest/download/artex-sbx
curl -fLO https://github.com/atmos/artex-sbx/releases/latest/download/artex-sbx.sha256
sha256sum -c artex-sbx.sha256 && install -Dm755 artex-sbx ~/.local/bin/artex-sbx
```

**2. Start it.**

```sh
artex-sbx up
```

The first time, this sets up the firewall (it asks for sudo), creates the VM and builds
ARTEX inside it, so it takes a while. It finishes by printing the web address and a
setup token. At this point the allow-list is empty, so ARTEX can't reach anything yet,
not even its model.

**3. Connect it to your model.** Open `~/.local/state/artex-sbx/artex.env`, remove the
`#` from the example lines, and fill in your model:

```sh
ARTEX_LLM_PROVIDER=openai
ARTEX_LLM_BASE_URL=http://192.168.1.20:4000/v1
ARTEX_LLM_MODEL=my-model
ARTEX_LLM_PRIVATE_ENDPOINTS=192.168.1.20:4000
OPENAI_API_KEY=...
```

Then let ARTEX reach the model, and restart so ARTEX reads the new settings:

```sh
artex-sbx network-allow-list add http://192.168.1.20:4000 llm-gateway
artex-sbx restart
```

**4. Open the web UI.** Go to the address `up` printed (usually http://127.0.0.1:8787),
or run `artex-sbx open`, and set a password with the setup token. `artex-sbx token` prints the token again.

**5. Add a target.** Put the site you're testing on the allow-list the same way.
Then approve it in the scope of the ARTEX task that uses it. A target needs both.

```sh
artex-sbx network-allow-list add https://app.example.com
```

## Day to day

| | |
| --- | --- |
| `artex-sbx up` | Start the VM and ARTEX |
| `artex-sbx down` | Stop them and give the memory back. Your data stays on the VM's disk |
| `artex-sbx status` | See what's running and whether the firewall is in place |
| `artex-sbx backup` | Save everything to one file |
| `artex-sbx restore <file>` | Load a backup, on this machine or a new one |
| `artex-sbx network-allow-list list` | See where ARTEX is allowed to go |
| `artex-sbx logs --denied` | See where ARTEX tried to go and was stopped |

All the commands are in [Commands](docs/commands.md).

**Running it on another machine?** Add `--host` with any name ssh accepts. The command
runs on that Linux machine, and the web UI is forwarded back to the machine you're
typing on.

```sh
artex-sbx --host linux-box up
```

## How it works

The VM's only network card is a virtual one on your host. Everything the VM sends
arrives there and is checked by one firewall table in your host's kernel. If the
destination address and TCP port are on the allow-list, the traffic goes on. If not, it's
dropped, whether it was headed for the internet or for your own machine.

The firewall sees addresses, not names. If a site sits behind a CDN, allowing it also
allows other sites on the same address. That's why ARTEX's own task scope, which
checks names, is the second gate a target has to pass.

Three short animations show the design:
[the first `up`](https://atmos.org/artex-sbx/motion/up-linux.html),
[opening the allow-list for a model](https://atmos.org/artex-sbx/motion/allow-list-linux.html),
and [a task reaching a target](https://atmos.org/artex-sbx/motion/target-linux.html).

## Learn more

- [Installing](docs/installing.md): packages, KVM access, and running it on another machine
- [How it works](docs/how-it-works.md): the VM, the firewall and how names are handled
- [Commands](docs/commands.md): every command and option
- [Settings](docs/settings.md): `artex.env`, the model and the knobs you can turn
- [What it installs](docs/what-it-installs.md): everything it puts on your machine, and how to remove it
- [Strengths and limits](docs/strengths-and-limits.md): what it protects against, and what it doesn't
- [What was tested](docs/what-was-tested.md)

---

artex-sbx runs ARTEX ([BaaRai/ARTEX](https://github.com/BaaRai/ARTEX)) v0.7.2, unmodified.
