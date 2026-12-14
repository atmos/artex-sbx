# Installing

You need an Apple-silicon Mac with Apple's Command Line Tools
(`xcode-select --install`), because the gate runs on the `python3` they provide.
Nothing else: no Homebrew, no sudo, no firewall rules, no change to a system setting.

Lima does not have to be installed. If `limactl` is on your PATH (from
`brew install lima`, say), the script uses it and needs 2.3 or later. If it is not,
`up` downloads Lima 2.3.1 from Lima's GitHub releases, checks it against a checksum
kept in the script, and unpacks it into `state/lima/`.

Install the script into `~/.local/bin`. It is one file, and this needs no sudo and no
git:

```sh
mkdir -p ~/.local/bin
curl -fL -o ~/.local/bin/artex-sandbox-ctl https://raw.githubusercontent.com/atmos/artex-sandbox-ctl/v0.1.0/bin/artex-sandbox-ctl
chmod +x ~/.local/bin/artex-sandbox-ctl
```

To upgrade, run the same commands with the newer version in the address.
`artex-sandbox-ctl version` says which one you have. From a clone, a symlink works
too: `ln -s "$PWD/bin/artex-sandbox-ctl" ~/.local/bin/artex-sandbox-ctl`.

macOS does not put `~/.local/bin` on the PATH. If yours does not have it yet, add
this line to `~/.zshrc` and open a new terminal:

```sh
export PATH="$HOME/.local/bin:$PATH"
```
