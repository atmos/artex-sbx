# Commands

| Command | What it does |
| --- | --- |
| `setup [--rebuild]` | Creates the gate and the guest, installs Docker, checks out ARTEX at the pinned commit and builds its four images |
| `up` | Runs `setup` if needed, starts everything, opens the tunnel and prints the address |
| `down` | Stops ARTEX, shuts the guest down and stops the gate. Data stays on the guest's disk |
| `restart` | Applies changes to `state/artex.env` |
| `status` | Shows the guest, the confinement, the gate, each service and ARTEX's health |
| `open [--print]` | Opens the web UI. Ports 8787 and 8788 are tried first, then the next pairs up to 8801 and 8802 |
| `token` | Prints the setup token, while no password is set |
| `shell [command…]` | Opens a shell in the guest, in ARTEX's checkout |
| `psql` | Opens `psql` on ARTEX's database |
| `backup [--cold] [file]` | Writes a backup. See [Backup and restore](#backup-and-restore) |
| `restore <file>` | Loads a backup into the guest, creating the guest if there is none |
| `destroy --yes` | Takes a backup, then deletes the guest, the gate and the cached image |
| `gate start \| stop \| restart \| status` | Controls the gate by itself |

Logs:

| Command | What it shows |
| --- | --- |
| `logs [-f] [-n N]` | The panel's log |
| `logs --runner`, `--db`, `--all` | The runner's log, PostgreSQL's, or all three |
| `logs --tasks` | Tasks that have an egress audit, and tasks running now |
| `logs --egress [task]` | A task's egress audit. Without a task, the newest one |
| `logs --worker <task>` | A task's worker container |
| `logs --denied` | What the gate refused: where to and how often |
| `logs --gate` | Every connection the gate was asked for: `allow`, `deny`, `fail` (allowed, but the far end did not answer) or `cut` (the entry was removed, or went over its budget) |

The allow-list:

| Command | What it does |
| --- | --- |
| `network-allow-list list` | Lists the entries |
| `network-allow-list add <url \| host:port> [note]` | Adds an entry. `http://` means port 80 and `https://` means 443 unless you write a port |
| `network-allow-list rm <url \| host:port>` | Removes an entry and cuts its open connections |
| `network-allow-list budget <url \| host:port> <MB \| none \| default>` | Sets how much the guest may send to that entry in an hour. `none` lifts the budget for it, `default` goes back to `ARTEX_SBX_UP_HOUR_MB` |
| `network-allow-list apply` | Looks names up again and reloads the list |
| `network-allow-list show` | Shows the policy the gate has loaded, with connection counts and the bytes sent to each entry, and the profile the host agent runs under |
| `network-allow-list test [url…]` | Connects from the guest and reports each address as `open` or `blocked` |

## Sending limits

The gate counts every byte the guest sends, per address and port, and holds it to two
limits. What comes back to the guest is neither counted nor limited.

- **A rate.** All the guest's connections together send at most 1000 kbit/s
  (`ARTEX_SBX_UP_KBIT`). They share one allowance, so opening more connections does
  not send more.
- **A budget.** The guest may send at most 200 MB to one address and port in any hour
  (`ARTEX_SBX_UP_HOUR_MB`). When an entry would go over, the gate cuts its connections,
  writes a `cut` line to its log and refuses it until enough of the hour has passed.

`gate status` and `network-allow-list show` list what was sent to each entry since the
gate started, what was sent in the last hour, and its budget.

A model gateway that takes long prompts from several tasks at once can pass 200 MB in
an hour. Give it its own budget, or none:

```sh
artex-sandbox-ctl network-allow-list budget http://192.168.1.20:4000 1000
artex-sandbox-ctl network-allow-list budget http://192.168.1.20:4000 none
```

Raising a budget takes effect within a second. `gate restart` sets the counts back to
zero. The build window has the same rate, and the same budget for each address.

## The build window

Building ARTEX needs the internet, and the guest is closed from its first boot. So
`setup` opens the gate for the build and closes it afterwards. While it is open, the
guest can reach DNS at 1.1.1.1 and TCP ports 80 and 443 on public addresses. Private
address ranges stay refused, so a build cannot reach your network.

The end time is written into the policy and the gate enforces it. After 90 minutes
the window shuts, even if the script never came back.

## Backup and restore

```sh
artex-sandbox-ctl backup                 # state/backups/artex-<time>.tgz
artex-sandbox-ctl backup /Volumes/usb/artex.tgz
artex-sandbox-ctl restore state/backups/artex-<time>.tgz
```

A backup is one `.tgz` file holding:

- a `pg_dump` of ARTEX's database,
- ARTEX's `data/`, `keys/` and `skills/` folders,
- your `allow-list` and `artex.env`.

It is not a disk image. `--cold` stops ARTEX while the files are read.

The files matter as much as the database. The database's secrets are sealed with
`keys/secret.key`, and ARTEX will not start on a sealed database without that key.
Traffic captures, task workspaces, evidence and the egress audit are files, not
database rows.

**Treat a backup like a password.** It holds ARTEX's key and whatever is in
`artex.env`, in plain text. Nothing encrypts it.

`restore` does not delete what was there. It moves it to `~/artex-replaced-<time>/`
in the guest. It takes the backup's allow-list only if yours is empty. Use
`--allow-list` or `--no-allow-list` to choose. It does not put `artex.env` back: on a
new machine, copy it out of the backup yourself.

`destroy --yes` takes a backup first when ARTEX is up. `--no-backup` skips it.

**Moving to another machine.** Install the script there and `restore` the file.
Loading a backup into a plain ARTEX install, without this script, should be possible
by hand, since it is a `pg_dump` and a tar. That has not been tried.
