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
