# artex-sandbox-ctl on a Mac (archived)

This is the Mac version, kept as it was when work on it stopped. It is not maintained.
The project runs on a Linux host only now: [Why there is no Mac version](../../docs/why-no-mac.md).

- The script is `bin/artex-sandbox-ctl` in this folder. It was last at the top of the
  repository, as `bin/artex-sandbox-ctl`, at commit `172295a`.
- Its documents are in `docs/` here, and its two animated scenes in `motion/`.
- Where a document says `bin/artex-sandbox-ctl`, read `archive/mac/bin/artex-sandbox-ctl`.

What follows is its README, unchanged.

---

One bash script that runs [ARTEX](https://github.com/BaaRai/ARTEX) v0.7.1 in a virtual
machine on your Mac. It does three things for you:

- It lets the machine reach only the addresses on an allow-list you keep.
- It backs up ARTEX's data to one file.
- It restores that file on another machine, so your work can move with you.

ARTEX does not need this script. ARTEX needs Docker and a model. Isolating it all
in a network sandbox is all you really need.

## Getting started

[Install the script](docs/installing.md), then:

```sh
artex-sandbox-ctl up
```

Once a model and its allow-list entries are in place, it prints:

```text
==> starting ARTEX

ARTEX is up.  http://127.0.0.1:8787
  a password is already set: log in with it
  recording proxy: 127.0.0.1:8788
  model: qwen4-35b-a3b at http://192.168.1.20:4000/v1 (System > LLM, profile artex.env)
  isolation: ARTEX_SANDBOX=required, a worker and an egress proxy per task
  boundary: Lima's host agent confined (pid 8577); the gate on this Mac is the guest's one way out (pid 8563)
  allow-list: 2 entries (artex-sandbox-ctl network-allow-list list)
  logs: artex-sandbox-ctl logs -f     what was refused: artex-sandbox-ctl logs --denied
```

The first `up` creates the guest, builds ARTEX, starts it and prints its address and
a setup token. Open the address, enter the token and choose a password.

At this point the allow-list is empty, so ARTEX can reach nothing, its model included.

### The state folder

The script keeps the allow-list, `artex.env`, the gate's files and your backups
in `~/.local/state/artex-sandbox-ctl` It is outside the checkout, so `git
clean` or a fresh clone does not touch it.

So, tell it where the model is:

1. Edit `artex.env` in the state folder: provider, address, model name and key.
2. Add the model's address to the allow-list.
3. Restart.

```sh
artex-sandbox-ctl network-allow-list add http://192.168.1.20:4000 llm-gateway
artex-sandbox-ctl restart
```

Add each target you want to test the same way. A target must also be in the scope of
the task that uses it.

With a model and one target added, the allow-list and a restart look like this:

```console
$ cat ~/.local/state/artex-sandbox-ctl/allow-list
192.168.1.20:4000  http://192.168.1.20:4000   llm-gateway
192.168.1.30:8080  http://192.168.1.30:8080   -
$ artex-sandbox-ctl restart
==> restarting ARTEX and its runner
restarted
  model: qwen4-35b-a3b at http://192.168.1.20:4000/v1 (System > LLM, profile artex.env)
```

## More

- [Why this exists](docs/why-this-exists.md)
- [Installing](docs/installing.md)
- [How it works](docs/how-it-works.md)
- [Commands](docs/commands.md)
- [Settings](docs/settings.md)
- [What it installs](docs/what-it-installs.md)
- [Strengths and limits](docs/strengths-and-limits.md)
- [What was tested](docs/what-was-tested.md)
