#!/usr/bin/env bash
# Exercise command failures with temporary state and stand-ins for the VM and sudo.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
export ARTEX_SBX_STATE="$workdir/state" NO_COLOR=1
sed '$d' "$here/bin/artex-sbx" > "$workdir/library"
# shellcheck disable=SC1091
source "$workdir/library"
init_state

expect_failure() {
  local message="$1"; shift
  if ( "$@" ) > "$workdir/output" 2>&1; then die "unexpected success: $*"; fi
  grep -Fq "$message" "$workdir/output" || { cat "$workdir/output"; die "expected $message"; }
}

(
  need_tools() { :; }
  boundary_up() { :; }
  vm_state() { echo running; }
  start_guest() { :; }
  qemu_pid() { echo 123; }
  plumb() { :; }
  start_tunnel() { :; }
  guest_run() { [ "$1" = "$G_STATUS" ] && echo built=no; }
  open_window() { die "opened the window while ARTEX was still running"; }
  expect_failure "could not stop ARTEX" cmd_setup --rebuild
)
(
  WINDOW=open
  root() { return 1; }
  guest_run() { [ "$1" = "$G_DNS_CLOSE" ] && touch "$workdir/dns-cleanup"; }
  expect_failure "could not close the build window" close_window
  [ -e "$workdir/dns-cleanup" ] || die "guest DNS cleanup was skipped"
)
echo "ok    setup requires a successful stop and a closed firewall"

(
  need_guest() { :; }
  al_test_ready() { :; }
  guest_run() { return 255; }
  expect_failure "could not run" cmd_allow_list test 10.9.9.9:4000
  guest_run() { echo "blocked 10.9.9.9:4000"; }
  expect_failure "incomplete" cmd_allow_list test 10.9.9.9:4000 10.9.9.9:4001
  expect_failure "unexpected" cmd_allow_list test 10.9.9.9:4001
  cmd_allow_list test 10.9.9.9:4000 >/dev/null
)
echo "ok    a missing or failed connection test cannot pass"

(
  have() { :; }
  if ! sed --version >/dev/null 2>&1; then sed() { [ "$1" != -u ] || shift; command sed "$@"; }; fi
  pre="2026-12-23T10:00:00+0000 box kernel: artex-sbx"
  kernel_log() {
    echo "2026-12-23T10:00:00+0000 box kernel: usb 1-1: new device"
    echo "$pre allowed: IN=artex0 OUT=eth0 MAC=52:54 SRC=192.168.161.1 DST=10.0.0.5 LEN=60 TOS=0x00 PREC=0x00 TTL=63 ID=1 DF PROTO=TCP SPT=40000 DPT=443 WINDOW=64240 RES=0x00 SYN URGP=0 MARK=0xa7e0 "
    echo "$pre blocked: IN=artex0 OUT=eth0 MAC=52:54 SRC=192.168.161.1 DST=10.0.0.6 LEN=60 TTL=63 ID=1 PROTO=ICMP TYPE=3 CODE=3 [SRC=1.1.1.1 DST=10.0.0.5 LEN=60 PROTO=TCP SPT=1 DPT=443 WINDOW=0 ] "
  }
  want="2026-12-23T10:00:00+0000  allowed  TCP  10.0.0.5:443
2026-12-23T10:00:00+0000  blocked  ICMP  10.0.0.6"
  [ "$(show_connections 40 no)" = "$want" ] || die "connection log: $(show_connections 40 no)"
  [ "$(show_connections 1 no)" = "${want#*$'\n'}" ] || die "connection log: -n is not kept to"
  kernel_log() { return 1; }
  expect_failure "could not read" show_connections 40 no
)
echo "ok    the connection log shows the table's lines only, and a failed read is an error"

# Run the actual guest scripts in a scratch home. Use real tar files and stand
# in for Docker so that failures can be triggered at each stage.
mkdir -p "$workdir/guest/artex/data"
echo original > "$workdir/guest/artex/data/config.json"
cat > "$workdir/guest/stubs" <<'STUBS'
record() {
  echo "$1" >> "$HOME/events"
  [ "${fail_at:-}" != "$1" ]
}
d() {
  case "$*" in
    "compose ps --services "*) echo artex ;;
    "compose stop "*) record stop ;;
    "compose start artex") record start ;;
    "ps -q --filter "*) : ;;
    "compose exec -T postgres pg_dump "*) record dump && echo contents ;;
    "compose exec -T postgres postgres --version") echo "postgres (PostgreSQL) 16" ;;
    *) fail "unexpected docker command: $*" ;;
  esac
}
sudo() {
  [ "$1" = -n ] || fail "unexpected sudo arguments"
  shift
  case "$1" in
    tar) record files && "$@" ;;
    *) fail "unexpected sudo command: $*" ;;
  esac
}
STUBS
run_guest_script() {
  local script="$1"; shift
  HOME="$workdir/guest" bash -c "$G_COMMON"'source "$HOME/stubs"'$'\n'"$script" -- "$@"
}
expect_events() {
  local events
  events="$(xargs < "$workdir/guest/events")"
  [ "$events" = "$*" ] || die "expected $*, got $events"
  : > "$workdir/guest/events"
}
(
  # Without a key the script reports the model and stops before touching the database.
  env_file="$workdir/guest/artex/.env"
  echo ARTEX_LLM_PROVIDER=openai > "$env_file"
  expect_model() {
    local model
    model="$(run_guest_script "$G_LLM" | value model)"
    [ "$model" = "$1" ] || die "expected the model $1, got $model, with: $(xargs < "$env_file")"
  }
  expect_model gpt-6-luna
  echo ARTEX_LLM_BASE_URL=https://API.openai.com/v1 >> "$env_file"
  expect_model gpt-6-luna
  # ARTEX keeps the old default for a gateway, which may not serve the new model.
  for base in http://10.0.0.5:4000/v1 https://api.openai.com.example/v1; do
    printf '%s\n' ARTEX_LLM_PROVIDER=openai "ARTEX_LLM_BASE_URL=$base" > "$env_file"
    expect_model gpt-4o
  done
  echo ARTEX_LLM_MODEL=local-model >> "$env_file"
  expect_model local-model
  echo ARTEX_LLM_PROVIDER=openai-responses > "$env_file"
  expect_model gpt-6.2-sol
)
echo "ok    the OpenAI models default to ARTEX's choices and respect artex.env"

(
  guest_run() { run_guest_script "$@"; }
  out="$workdir/saved.tgz"
  make_backup "$out" cold >/dev/null
  expect_events stop dump files start
  outer="$(tar -xOzf "$out" MANIFEST)"
  [ "$(value artex-sbx <<< "$outer")" = "$CTL_VERSION" ]
  [ "$(value artex_ref <<< "$outer")" = "$ARTEX_REF" ]
  [ "$(value artex_commit <<< "$outer")" = "$ARTEX_COMMIT" ]
  [ "$(tar -xOzf "$out" artex.tar | tar -xOf - MANIFEST | value artex_ref)" = "$ARTEX_REF" ]
  tar -xOzf "$out" artex.tar | tar -xOf - db.dump | grep -qx contents
  for stage in stop dump files; do
    export fail_at="$stage"
    expect_failure "backup failed in the guest" make_backup "$out" cold
    case "$stage" in
      stop) expect_events stop start ;;
      dump) expect_events stop dump start ;;
      files) expect_events stop dump files start ;;
    esac
  done
  unset fail_at
  tar() { case "$*" in *-czf*) return 1 ;; *) command tar "$@" ;; esac; }
  expect_failure "could not write" make_backup "$out" hot
  expect_events dump files
  tar -tzf "$out" >/dev/null || die "a failed backup overwrote the previous one"
)
echo "ok    cold backups stop before the dump and resume on failure"

(
  bring_up() { touch "$workdir/started"; }
  gssh() { cat >/dev/null; }
  guest_run() {
    if [ "$1" = "$G_RESTORE" ]; then
      [ "${reject:-}" != restore ] || return 1
      echo replaced=previous
    fi
  }
  boundary_there() { return 1; }
  guest_answers() { return 1; }
  original=$'10.9.9.9:4000\t10.9.9.9:4000\tlocal'
  printf '%s\n' "$original" > "$ALLOW_LIST"
  out="$workdir/import.tgz"
  mkdir "$workdir/unpacked"
  tar -C "$workdir/unpacked" -xzf "$workdir/saved.tgz"
  package_list() {
    printf '%s\n' "$1" > "$workdir/unpacked/allow-list"
    tar -C "$workdir/unpacked" -czf "$out" MANIFEST artex.tar allow-list
  }
  package_list $'10.9.9.9:4001\t10.9.9.9:4000\tmismatch'
  expect_failure "invalid backup allow-list" cmd_restore "$out" --allow-list
  package_list $'10.9.9.9:4001-4002\t10.9.9.9:4001-4002\trange'
  expect_failure "invalid backup allow-list" cmd_restore "$out" --allow-list
  [ ! -f "$workdir/started" ] || die "invalid allow-list reached the guest"
  package_list $'10.9.9.9:443\thttps://10.9.9.9\told entry\n10.9.9.9:4001\t10.9.9.9:4001\tnew entry\t25'
  reject=restore expect_failure "restore failed in the guest" cmd_restore "$out" --allow-list
  [ "$(cat "$ALLOW_LIST")" = "$original" ] || die "failed restore replaced the list"
  cmd_restore "$out" --no-allow-list >/dev/null
  [ "$(cat "$ALLOW_LIST")" = "$original" ] || die "restore ignored --no-allow-list"
  cmd_restore "$out" --allow-list >/dev/null
  grep -Fq "10.9.9.9 . 443" "$RULES"
  grep -Fq "its own budget: 25 MB" "$RULES"
)
echo "ok    only a successful restore can adopt a validated allow-list"

(
  # Exercise deletion only on this test's empty disk, with no network or VM.
  stop_tunnel() { :; }
  boundary_down() { :; }
  qemu_pid() { return 1; }
  : > "$DISK"
  expect_failure "disk is kept" cmd_destroy --yes
  [ -f "$DISK" ] || die "destroy deleted a stopped guest"
  guest_answers() { return 0; }
  guest_run() { echo health=200; return 255; }
  expect_failure "disk is kept" cmd_destroy --yes
  [ -f "$DISK" ] || die "destroy ignored an SSH failure"
  cmd_destroy --yes --no-backup >/dev/null
  [ ! -f "$DISK" ] || die "destroy ignored --no-backup"
)
echo "ok    destroy requires a backup or an explicit opt-out"

(
  cd "$workdir"
  STATE=local
  self="$workdir/client"
  mkdir -p far/.cache/artex-sbx
  echo existing > far/.cache/artex-sbx/restore.tgz
  echo archive > "local backup.tgz"
  cat > "$self" <<'CLIENT'
case "$1" in
  restore)
    [ "$(cat "$2")" = archive ] || exit 1
    echo "$2" >> received
    exit "${result:-0}" ;;
  _ports) echo "8787 8788" ;;
esac
CLIENT
  port_free() { return 0; }
  ssh() (
    cd far
    case "$*" in *" -N "*) return 0 ;; esac
    echo "$4" >> sockets
    bash -c "${!#}"
  )
  via_host box restore "local backup.tgz" >/dev/null
  result=17 via_host box restore "local backup.tgz" >/dev/null && die "lost remote failure" || [ "$?" = 17 ]
  [ "$(sort -u far/received | wc -l)" -eq 2 ] || die "uploads reused a path"
  while read -r path; do [ ! -e "far/$path" ] || die "remote copy left behind"; done < far/received
  [ "$(cat far/.cache/artex-sbx/restore.tgz)" = existing ] || die "overwrote an existing file"
  : > far/sockets
  via_host user@box status >/dev/null
  via_host user_box status >/dev/null
  [ "$(sort -u far/sockets | wc -l)" -eq 2 ] || die "SSH destinations share a control socket"
)
echo "ok    remote restore cleans up its own upload on success and failure"
echo "ok    distinct SSH destinations use distinct control sockets"
