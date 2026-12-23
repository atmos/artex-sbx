# artex-sbx

Runs [ARTEX](https://github.com/BaaRai/ARTEX) v0.7.2 in its own VM on an x86_64 Linux
host with KVM. It can reach only the addresses on your allow-list.

## Install

```sh
cd "$(mktemp -d)"
curl -fLO https://github.com/atmos/artex-sbx/releases/latest/download/artex-sbx
curl -fLO https://github.com/atmos/artex-sbx/releases/latest/download/artex-sbx.sha256
if command -v sha256sum >/dev/null; then sha256sum -c artex-sbx.sha256
else shasum -a 256 -c artex-sbx.sha256; fi &&
  mkdir -p ~/.local/bin && install -m 755 artex-sbx ~/.local/bin/artex-sbx
```

## Run

```sh
artex-sbx up                     # first run asks for sudo and builds the VM
$EDITOR ~/.local/state/artex-sbx/artex.env   # set your model
artex-sbx network-allow-list add http://192.168.1.20:4000 llm-gateway
artex-sbx network-allow-list add https://app.example.com
artex-sbx restart
artex-sbx open                   # web UI; `artex-sbx token` for the setup token
```

A target also has to be in the ARTEX task's scope.

```sh
artex-sbx status                 # what's running
artex-sbx logs --denied          # what was blocked
artex-sbx logs --connections     # every connection, allowed or blocked
artex-sbx backup                 # everything to one file; `restore <file>` to load it
artex-sbx down                   # stop the VM
artex-sbx --host linux-box up    # run on another machine over ssh
```

More: [installing](docs/installing.md), [commands](docs/commands.md),
[settings](docs/settings.md), [how it works](docs/how-it-works.md),
[strengths and limits](docs/strengths-and-limits.md).
