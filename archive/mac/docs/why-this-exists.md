# Why this exists

This started as a plan to harden ARTEX from the outside: wrap it, isolate what its
agents run, and control what they can reach.

Reading ARTEX and running it changed the plan. ARTEX is good software, and what I
meant to add was already in it:

- **Each task is isolated.** With `ARTEX_SANDBOX=required`, ARTEX's runner gives every
  task its own worker container, running as a separate user, on a network whose only
  exit is that task's egress proxy.
- **Each task has a scope, so it can work against a live target.** The proxy lets
  through what the operator approved for that task and refuses the rest. Private
  addresses are refused unless the scope names them.
- **Each task leaves a record.** Every connection goes into
  `data/egress-audit/<task>/egress.jsonl`.
- **It needs very little.** ARTEX is one Docker Compose stack: a web panel, PostgreSQL
  and the runner. It runs on a Mac or a Linux machine. The only outside service it
  needs is a model to talk to: one or more inference endpoints, hosted or on your own
  network.

So this script does not change ARTEX. There is no fork and no patch. It runs ARTEX's
own Compose file, at a pinned commit, with isolation required. The lesson: run ARTEX
whole, and add only what ARTEX leaves to the person running it.

That is four things:

1. **A second boundary that does not rely on ARTEX.** ARTEX's scope is enforced by
   ARTEX, per task, in containers on the machine it runs on. The panel, the runner
   (which holds the Docker socket) and anything that escapes a worker are not behind a
   task's proxy. On your own machine they can reach your whole network. Here, ARTEX
   runs in a guest with its own kernel, and an allow-list is enforced outside that
   guest. A task reaches a target only if the target is on the allow-list and in the
   task's scope.
2. **A complete backup.** ARTEX's work is a database, a key that unlocks it, and files:
   traffic captures, task workspaces, evidence and the egress audit. They are only
   useful together. `backup` writes them to one file.
3. **Portability.** `restore` loads that file into a fresh guest on another Mac.
4. **A repeatable install.** The ARTEX tag is checked against a known commit, the
   images are built once, and `up`, `down`, `status` and `logs` are one command each.

### Should you use it?

Run ARTEX by itself if:

- you are happy for it to reach everything on the machine and network it runs on,
- you trust its per-task scope as the only boundary, or
- your agents need to install tools while they run, or need UDP or ICMP.

Run it under this script if:

- it runs on your own Mac, on a network with things a task must never touch,
- you want a boundary that still holds if ARTEX or a container fails, or
- you want backups and a way to move your work between machines.

The price is Lima, a guest that takes 24 GB of memory by default, a long first build,
and the [limits](strengths-and-limits.md#limits).
