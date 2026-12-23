# Commands

| Command | What it does |
| --- | --- |
| `setup [--rebuild]` | Makes the tap and loads the firewall (sudo), makes the guest, installs Docker, checks out ARTEX at the pinned commit and builds its four images |
| `up` | Runs `setup` if needed, starts everything, opens the tunnel and prints the address |
| `down` | Stops ARTEX, shuts the guest down and removes the tap and the table (sudo). Data stays on the guest's disk |
| `restart` | Applies changes to `state/artex.env` |
| `status` | Shows the guest, the boundary, each service and ARTEX's health. It says whether the table is loaded only when sudo does not need to ask |
| `open [--print]` | Opens the web UI. Ports 8787 and 8788 are tried first, then the next pairs up to 8801 and 8802. A browser opens only when the host has a desktop |
| `token` | Prints the setup token, while no password is set |
| `shell [command…]` | Opens a shell in the guest, in ARTEX's checkout |
| `psql` | Opens `psql` on ARTEX's database |
| `backup [--cold] [file]` | Writes a backup. See [Backup and restore](#backup-and-restore) |
| `restore <file>` | Loads a backup into the guest, creating the guest if there is none |
| `destroy --yes` | Takes a backup, then deletes the guest, the tap, the table and the cached image |
| `--host <name> <command>` | Runs any of these on another machine over ssh. See [Another machine](#another-machine) |

Logs:

| Command | What it shows |
| --- | --- |
| `logs [-f] [-n N]` | The panel's log |
| `logs --runner`, `--db`, `--all` | The runner's log, PostgreSQL's, or all three |
| `logs --tasks` | Tasks that have an egress audit, and tasks running now |
| `logs --egress [task]` | A task's egress audit. Without a task, the newest one |
| `logs --worker <task>` | A task's worker container |
| `logs --denied` | Where the guest tried to go and how many packets were dropped, as the kernel counted since the table was last loaded (sudo). These are counts, so `-f` does nothing |
| `logs --connections` | Each connection the guest opened and each packet that was blocked: time, `allowed` or `blocked`, protocol, address and port (sudo). See [The connection log](#the-connection-log) |

The allow-list:

| Command | What it does |
| --- | --- |
| `network-allow-list list` | Lists the entries |
| `network-allow-list add <url \| host:port> [note]` | Adds an entry. `http://` means port 80 and `https://` means 443 unless you write a port |
| `network-allow-list rm <url \| host:port>` | Removes an entry. What the guest sends there is dropped from the next packet on |
| `network-allow-list budget <url \| host:port> <MB \| none \| default>` | Sets how much the guest may send to that entry in an hour. `none` lifts the budget for it, `default` goes back to `ARTEX_SBX_UP_HOUR_MB` |
| `network-allow-list apply` | Looks names up again and loads the table again |
| `network-allow-list show` | Prints the table as the kernel has it loaded, with its counters (sudo) |
| `network-allow-list test [url…]` | Connects from the guest and reports each address as `open` or `blocked` |

Every allow-list change loads the table again when it is loaded, and asks for sudo to
do it.

## Sending limits

The kernel holds what the guest sends to two limits, with `limit` rules in the same
table. What comes back to the guest is neither counted nor limited.

- **A rate.** All the guest's connections together send at most 1000 kbit/s
  (`ARTEX_SBX_UP_KBIT`).
- **A budget.** The guest may send at most 200 MB to one address and port in any hour
  (`ARTEX_SBX_UP_HOUR_MB`). An entry can have its own:

```sh
artex-sbx network-allow-list budget http://192.168.1.20:4000 1000
artex-sbx network-allow-list budget http://192.168.1.20:4000 none
```

How the kernel counts:

- **Whole packets are counted, not bytes of data.** Headers count, and so do the
  acknowledgements the guest sends while it downloads. A large download uses a few
  percent of its size from the budget of the address it comes from.
- **A budget is a bucket, not a count of the last hour.** The kernel has no "in the
  last hour". An entry's bucket holds half its budget and refills at half its budget
  an hour. That never lets more than the budget through in any one hour. Over a
  long run it lets through half the budget an hour.
- **Over the budget, packets are dropped.** The connection stalls and times out. It is
  not cut, and nothing is logged. `network-allow-list show` has a counter on each
  limit.
- **Every load starts the buckets full.** An allow-list change loads the table again,
  and so does `up`.

## The connection log

```sh
artex-sbx logs --connections -n 100
artex-sbx logs --connections -f
```

```
2026-12-23T10:00:00+00:00  allowed  TCP  192.168.1.20:4000
2026-12-23T10:00:04+00:00  blocked  TCP  9.9.9.9:443
```

The table writes these lines to the host's kernel log, and the command reads them back
from the systemd journal. The guest cannot edit them. Unlike the counts in
`logs --denied`, they stay after an allow-list change and after `down`.

- **`allowed` means the firewall let it through,** not that the other end answered. An
  attempt nobody answers is sent again, and can be logged again.
- **`blocked` is one line a packet.** A program that keeps trying makes several.
- **There is a most it will log:** 50 allowed connections a second after a burst of
  1000, and 10 blocked packets a second after a burst of 100. What is over that is
  let through or dropped just the same. `network-allow-list show` counts the allowed
  ones that were not logged, and `logs --denied` counts every blocked TCP and UDP packet.
- **What a sending limit drops is not logged.** `network-allow-list show` counts it.
- **How long it is kept is up to the host's journal.** Some hosts keep it in memory
  only, and it is gone after a reboot. `backup` does not include it.

## The build window

Building ARTEX needs the internet, and the guest is closed from its first boot. So
`setup` opens the firewall for the build and closes it afterwards. Private address
ranges stay dropped, so a build cannot reach your network.

The window is the tap's name in a set, with a timeout. While it is there, the guest can
reach DNS at the build servers and TCP ports 80 and 443 on public addresses. The
script takes it out when the build ends. If the script never comes back, the kernel
takes it out after 90 minutes. A build is long, so the script keeps sudo's permission
alive while it runs.

## Backup and restore

```sh
artex-sbx backup                 # state/backups/artex-<time>.tgz
artex-sbx backup /mnt/usb/artex.tgz
artex-sbx restore state/backups/artex-<time>.tgz
```

A backup is one `.tgz` file holding:

- a `pg_dump` of ARTEX's database,
- ARTEX's `data/`, `keys/` and `skills/` directories,
- your `allow-list` and `artex.env`.

`--cold` stops the panel and runner before dumping the database and reading the
files. It refuses to proceed if task containers are still running. It restarts the
services that were running, even if the backup fails. An existing backup file is
replaced only when the new archive is complete.

The file says which format it is (`format=1` in its `MANIFEST`). `restore` refuses a
format it does not know, so an older script never half-reads a newer backup.

The files matter as much as the database. The database's secrets are sealed with
`keys/secret.key`, and ARTEX will not start on a sealed database without that key.
Traffic captures, task workspaces, evidence and the egress audit are files, not
database rows.

**Treat a backup like a password.** It holds ARTEX's key and whatever is in
`artex.env`, in plain text. Nothing encrypts it.

`restore` needs room in the guest for both copies. It unpacks the files and loads a
separate database before replacing anything. It saves the previous files and a
database dump under `~/artex-replaced-<time>.<suffix>/` in the guest. If the restore
fails after stopping ARTEX, run `up` to start it again.

`restore` takes the backup's allow-list only if yours is empty. Use `--allow-list`
or `--no-allow-list` to choose. It checks imported entries before starting the
guest and applies them after restoring the data. On a new machine, copy
`artex.env` out of the backup yourself.

`destroy --yes` keeps the guest disk if it cannot take a cold backup. If ARTEX
is down, run `up` first. To delete the guest without taking a backup, use
`destroy --yes --no-backup`.

**Moving to another machine.** Install the script there and `restore` the file.
Loading a backup into a plain ARTEX install, without this script, should be possible
by hand, since it is a `pg_dump` and a tar. That has not been tried.

## Another machine

```sh
artex-sbx --host linux-box up
artex-sbx --host linux-box status
artex-sbx --host linux-box network-allow-list test
artex-sbx --host linux-box down
```

Every command works this way. A few things to know:

- **The web UI** is at this machine's loopback. `up` prints the address. If 8787 and
  8788 are taken here, the next free pair is used.
  `open` opens the tunnel again after a restart of either machine.
- **`backup`** writes its file on the far machine and says so. A path you give is a
  path there.
- **`restore <file>`** takes a file on this machine if there is one by that name,
  copies it over and restores it. The remote shell removes that temporary copy
  when the command exits. Otherwise the path is one on the far machine and the
  original file stays there.
- **Settings** in your shell (`ARTEX_SBX_UP_KBIT` and the like) go along, except the
  state directory and `ARTEX_SBX_BIND`, which are about this machine.
- **`down`** also closes this machine's tunnel.
