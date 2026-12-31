# Settings

| Variable | Default | What it sets |
| --- | --- | --- |
| `ARTEX_SBX_STATE` | `~/.local/state/artex-sbx`, or the checkout's `state/` if it has one | The state directory |
| `ARTEX_SBX_MEMORY_MB`, `_CPUS` | 24576, 6 | The guest's memory and processors, read at every start. A host with less than 32 GB or fewer than 6 processors gives the guest half its memory and all its processors |
| `ARTEX_SBX_DISK_GB` | 36 | The guest's disk. Fixed when the guest is made |
| `ARTEX_SBX_SUBNET` | `192.168.161` | The network on the tap: `.1` is the guest, `.2` the host. Fixed when the guest is made: `up` refuses a guest that was made on another one |
| `ARTEX_SBX_BIND` | `127.0.0.1` | Where the web tunnel listens |
| `ARTEX_SBX_BUILD_MINUTES`, `_BUILD_DNS` | 90, `1.1.1.1 9.9.9.9` | The build window |
| `ARTEX_SBX_UP_KBIT` | 1000 | The most the guest may send, in kbit/s, over all its connections together. 0 is no limit |
| `ARTEX_SBX_UP_HOUR_MB` | 200 | The most the guest may send to one address and port in an hour, in MB. 0 is no limit. An entry can have its own: `network-allow-list budget` |
| `ARTEX_SBX_REPO` | upstream | A mirror to clone from. The commit is still checked |
| `ARTEX_SBX_HOST` | none | Another machine to run every command on, as `--host` does |

The two sending limits are written into the table whenever a command writes it: `up`,
`setup` and every `network-allow-list` change. Set them the same way each time, in
your shell's profile for one, or the next command puts the defaults back.

## artex.env and the model

`state/artex.env` is ARTEX's environment: the model's provider, address, name and key.
It is copied into the guest at `up` and `restart`. The two secrets Compose needs, the
database password and the runner token, are made in the guest at first setup and never
leave it.

A model on a private address needs two things: its address on the allow-list, and
`ARTEX_LLM_PRIVATE_ENDPOINTS=<host>:<port>` in `artex.env`.

For OpenAI Chat Completions (`ARTEX_LLM_PROVIDER=openai`), set `ARTEX_LLM_MODEL`
to choose a model. If you leave it empty, ARTEX v0.7.3 uses `gpt-6-luna` at OpenAI's
own address and `gpt-4o` at any other `ARTEX_LLM_BASE_URL`. For `openai-responses` it
uses `gpt-6.2-sol`.

**The model also shows in the web UI.** ARTEX v0.7.3 runs tasks on a model set in its
environment, but System > LLM lists only the profiles in its database, so the model
looks unset there. To fix that, `up` and `restart` save the model from `artex.env` as
a profile named `artex.env` and print it.

- The profile is written when it is missing, or when the model, address or key in
  `artex.env` changed.
- It becomes the active profile only if there is none.
- Edits you make in the UI stay until `artex.env` changes again.
- If you delete the profile, the next `up` writes it back. To drop the model, take it
  out of `artex.env`.
- Writing the profile restarts the panel once, because ARTEX reads its profiles and
  seals keys when it starts.
- A `bedrock-gateway` model is left to the environment.
- With no key in `artex.env`, `up` says so and writes nothing.
