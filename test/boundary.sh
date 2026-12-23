#!/usr/bin/env bash
# The boundary, loaded for real and tried: the table as bin/artex-sbx writes it, in a
# Linux kernel, with a network namespace standing in for the guest.
#
#   test/boundary.sh            needs Docker, and nothing else. Runs on a Mac too.
#
# It runs in a privileged ubuntu:24.04 container, once as each of five kinds of host:
# one that forwards already, one that forwards nothing (the script turns forwarding on
# and guards it), one whose iptables drops forwarded packets by default (Docker's and
# ufw's do), and two with reverse-path filtering on, strict and loose (most
# distributions ship one or the other). Nothing here starts QEMU: what is tested is what the kernel does with
# a packet that arrives on artex0, and what `down` leaves behind.
set -u

if [ ! -f /.dockerenv ] || [ -z "${BOUNDARY_HOST:-}" ]; then
  here="$(cd "$(dirname "$0")/.." && pwd)"
  rc=0
  # The kernel logs for its first network namespace only, and a container is in another.
  # Turn that on for the run, then put it back.
  log_all() {
    docker run --rm --privileged --network host ubuntu:24.04 \
      sh -c 'f=/proc/sys/net/netfilter/nf_log_all_netns; cat $f && echo "$1" > $f' sh "$1"
  }
  log_was="$(log_all 1)" || { echo "could not turn on firewall logging for containers"; exit 9; }
  trap 'log_all "$log_was" >/dev/null' EXIT
  trap 'exit 130' INT TERM
  for kind in ${BOUNDARY_KINDS:-forwards no-forwarding iptables-drop strict-rp-filter loose-rp-filter}; do
    echo "=== a host that: $kind"
    docker run --rm --privileged -e BOUNDARY_HOST="$kind" -v "$here:/repo:ro" ubuntu:24.04 \
      bash /repo/test/boundary.sh || rc=1
  done
  [ "$rc" -eq 0 ] && echo "=== all passed" || echo "=== FAILED"
  exit "$rc"
fi

# ---- in the container -----------------------------------------------------------------
export DEBIAN_FRONTEND=noninteractive
apt-get -qq update >/dev/null && apt-get -qq install -y nftables iproute2 iptables iputils-ping netcat-openbsd procps >/dev/null 2>&1 \
  || { echo "could not install nftables and iproute2 in the container"; exit 9; }

# The script, without its last line, so that its functions can be called one at a time.
[ "$(tail -n 1 /repo/bin/artex-sbx)" = 'main "$@"' ] || { echo 'bin/artex-sbx no longer ends in: main "$@"'; exit 9; }
sed '$d' /repo/bin/artex-sbx > /tmp/artex-sbx-lib
export ARTEX_SBX_STATE=/tmp/state NO_COLOR=1

case "$BOUNDARY_HOST" in
  no-forwarding) sysctl -qw net.ipv4.ip_forward=0 ;;
  iptables-drop) iptables -P FORWARD DROP ;;
  # Reverse-path filtering, as most distributions ship it: strict (1) or loose (2).
  strict-rp-filter) sysctl -qw net.ipv4.conf.all.rp_filter=1 net.ipv4.conf.default.rp_filter=1 ;;
  loose-rp-filter)  sysctl -qw net.ipv4.conf.all.rp_filter=2 net.ipv4.conf.default.rp_filter=2 ;;
esac
echo "      rp_filter here: all $(cat /proc/sys/net/ipv4/conf/all/rp_filter), default $(cat /proc/sys/net/ipv4/conf/default/rp_filter)"
srcmark_before="$(cat /proc/sys/net/ipv4/conf/all/src_valid_mark)"
forwarding_before="$(cat /proc/sys/net/ipv4/ip_forward)"

# A machine on the "local network" at 10.9.9.9, listening on two ports, and a listener
# on this host itself.
ip netns add lan
ip link add lan0 type veth peer name eth0 netns lan
ip addr add 10.9.9.1/24 dev lan0; ip link set lan0 up
ip -n lan addr add 10.9.9.9/24 dev eth0; ip -n lan link set eth0 up; ip -n lan link set lo up
ip -n lan route add default via 10.9.9.1
ip netns exec lan sh -c 'nc -lk 4000 >/tmp/sink 2>/dev/null & nc -lk 4001 >/dev/null 2>&1 &'
nc -lk 8000 >/dev/null 2>&1 &

# Keep the public-address probes inside the container. Give even the blocked
# ports a listener so a missing service cannot look like a firewall drop.
(
  set -e
  ip netns add wan
  ip link add wan0 type veth peer name eth0 netns wan
  ip addr add 10.9.10.1/30 dev wan0
  ip link set wan0 up
  ip -n wan addr add 10.9.10.2/30 dev eth0
  ip -n wan link set eth0 up
  ip -n wan link set lo up
  ip -n wan route add default via 10.9.10.1
  for addr in 9.9.9.9 1.1.1.1 8.8.8.8; do
    ip -n wan addr add "$addr/32" dev lo
    ip route add "$addr/32" via 10.9.10.2 dev wan0
  done
) || exit 9
for port in 443 53 853; do
  ip netns exec wan nc -4lk "$port" >/dev/null &
done

# shellcheck disable=SC1091
source /tmp/artex-sbx-lib
set +e +u +o pipefail
# No journal runs here. The kernel's own log has the lines, in the journal's shape. It is
# shared with other containers, so only what came after this run began is read.
echo "artex-sbx test $$ $BOUNDARY_HOST begins" > /dev/kmsg
have journalctl || journalctl() { :; }
kernel_log() {
  dmesg --time-format iso | awk -v m="artex-sbx test $$ $BOUNDARY_HOST begins" 'index($0, m) { n = NR } { l[NR] = $0 } END { for (i = n + 1; i <= NR; i++) print l[i] }' \
    | sed 's/^\([^ ]*\) /\1 host kernel: /'
}
logged() { # logged <yes|no> <text> <what>
  local got=no
  show_connections 100000 no | grep -qE "  $2\$" && got=yes
  if [ "$got" = "$1" ]; then ok "$3"; else bad "$3: '$2' in the log is $got, not $1"; fi
}
quiet() { "$@" 2>&1 | sed 's/^/      /'; }

quiet eval 'init_state; cmd_allow_list add 10.9.9.9:4000 sink'
# Another application can have rules at the same priority before and during a run.
ip rule add pref "$ROUTE_PREF" from 192.0.2.1 lookup main || exit 9
( init_state; resolve_names; boundary_up closed ) 2>&1 | sed 's/^/      /'

# The script made a tap. A tap carries packets only with QEMU on it, so a veth of the
# same name takes its place: the table and the routing rule go by the name.
ip link del artex0
ip netns add guest
ip link add artex0 type veth peer name eth0 netns guest
ip addr replace "$HOST_IP/30" dev artex0; ip link set artex0 up
ip -n guest link set eth0 address "$GUEST_MAC"
ip -n guest addr add "$GUEST_IP/30" dev eth0; ip -n guest link set eth0 up; ip -n guest link set lo up
ip -n guest route add default via "$HOST_IP"
ip netns exec guest sh -c 'nc -lk 22 >/dev/null 2>&1 &'
sleep 1

for endpoint in 9.9.9.9:443 9.9.9.9:853 1.1.1.1:53 1.1.1.1:443 8.8.8.8:53; do
  nc -4z -w 2 "${endpoint%:*}" "${endpoint##*:}" || {
    echo "test listener unreachable from host: $endpoint" >&2
    exit 9
  }
done

mine="$(ip -4 -o addr show eth0 | awk '{ print $4 }' | cut -d/ -f1)"
fails=0
ok()  { echo "  ok    $*"; }
bad() { echo "  FAIL  $*"; fails=$((fails + 1)); }
from() { ip netns exec "$1" timeout 4 bash -c "exec 3<>/dev/tcp/$2/$3" 2>/dev/null && echo open || echo blocked; }
expect() { # expect <open|blocked> <host> <port> <what>
  local got; got="$(from guest "$2" "$3")"
  if [ "$got" = "$1" ]; then ok "$4: $2:$3 is $got"; else bad "$4: $2:$3 is $got, not $1"; fi
}
sunk() { stat -c %s /tmp/sink; }
between() { # between <n> <low> <high> <what>
  if [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; then ok "$4: $1 bytes"; else bad "$4: $1 bytes, not $2 to $3"; fi
}

echo "  closed, with one entry"
ip rule | grep -q "^$ROUTE_PREF:.*from 192\.0\.2\.1 " && ok "up kept the host's routing rule" || bad "up removed the host's routing rule"
expect open    10.9.9.9 4000 "on the allow-list"
expect blocked 10.9.9.9 4001 "another port of the same host"
expect blocked "$HOST_IP" 8000 "this host, on the tap"
expect blocked "$mine" 8000 "this host, another of its addresses"
expect blocked 10.9.9.1 8000 "this host, its address on the local network"
cmd_allow_list add 10.9.9.1:8000 >/dev/null || exit 9
expect blocked 10.9.9.1 8000 "even a listed address cannot open a host service"
show_denied 20 no | grep -q "10.9.9.1:8000" && ok "host drops are counted" || bad "missing host drop"
cmd_allow_list rm 10.9.9.1:8000 >/dev/null || exit 9
expect blocked 9.9.9.9 443 "public, not listed"
ip netns exec guest ping -c 1 -W 2 10.9.9.9 >/dev/null
case $? in
  0) bad "ping to an allow-listed host got out" ;;
  1) ok "ping is dropped" ;;
  *) bad "could not run the ping test" ;;
esac
[ "$(from lan "$GUEST_IP" 22)" = blocked ] && ok "the local network cannot open a connection to the guest" || bad "the local network reached the guest"
timeout 4 bash -c "exec 3<>/dev/tcp/$GUEST_IP/22" 2>/dev/null && ok "this host reaches the guest's ssh port" || bad "this host cannot reach the guest"
show_denied 20 no | grep -q "9.9.9.9:443" && ok "logs --denied counts the drop" || bad "logs --denied does not show 9.9.9.9:443"
cmd_status | grep -q "is loaded (closed)" && ok "status says the table is loaded" || bad "status: $(cmd_status | sed -n 2p)"

if [ "$BOUNDARY_HOST" = no-forwarding ]; then
  [ "$(from lan 1.1.1.1 443)" = blocked ] && ok "forwarding is on for the guest only: the local network is not forwarded" \
    || bad "this host forwards for the local network now"
fi

echo "  the connection log"
logged yes "allowed  TCP  10\.9\.9\.9:4000" "a connection let through is logged"
logged yes "blocked  TCP  10\.9\.9\.9:4001" "a blocked port is logged"
logged yes "blocked  TCP  10\.9\.9\.1:8000" "a blocked host service is logged"
logged yes "blocked  ICMP  10\.9\.9\.9" "a blocked ping is logged"
logged no  "allowed  TCP  10\.9\.9\.9:4001" "a blocked port is not logged as allowed"
logged no  "blocked  TCP  10\.9\.9\.9:4000" "a connection let through is not logged as blocked"

echo "  the sending limits"
before="$(sunk)"; head -c 5000000 /dev/zero | ip netns exec guest timeout 4 nc 10.9.9.9 4000; sleep 1
between $(( $(sunk) - before )) 350000 1000000 "4 seconds at 1000 kbit/s"
( UP_KBIT=0; cmd_allow_list budget 10.9.9.9:4000 2 ) >/dev/null 2>&1
before="$(sunk)"; head -c 3000000 /dev/zero | ip netns exec guest timeout 6 nc 10.9.9.9 4000; sleep 1
between $(( $(sunk) - before )) 800000 1100000 "3 MB sent to an entry with a budget of 2 MB an hour"
( UP_KBIT=0; UP_HOUR_MB=2; cmd_allow_list budget 10.9.9.9:4000 default ) >/dev/null 2>&1
before="$(sunk)"; head -c 3000000 /dev/zero | ip netns exec guest timeout 6 nc 10.9.9.9 4000; sleep 1
between $(( $(sunk) - before )) 800000 1100000 "3 MB sent under a default budget of 2 MB an hour"

echo "  an entry removed"
cmd_allow_list rm 10.9.9.9:4000 >/dev/null 2>&1
expect blocked 10.9.9.9 4000 "removed"
logged yes "allowed  TCP  10\.9\.9\.9:4000" "the log outlives a change to the allow-list"
logged yes "blocked  TCP  10\.9\.9\.9:4000" "the removed entry is logged as blocked"

echo "  the build window"
( write_policy build; load_rules ) 2>&1 | sed 's/^/      /'
[ "$(policy_mode)" = build ] && ok "the rules say build" || bad "mode is $(policy_mode)"
# A failed load leaves the kernel and the file in different modes.
was="$(window_until)"
write_policy closed
cmd_status | grep -q "is loaded (build)" && ok "status reads the live window" || bad "status missed the open window"
write_policy build "$was"
expect open    9.9.9.9 443 "public web"
expect open    1.1.1.1 53 "a build DNS server"
expect blocked 8.8.8.8 53 "another DNS server"
expect blocked 9.9.9.9 853 "public, another port"
expect blocked 10.9.9.9 4001 "a private address"
expect blocked "$HOST_IP" 8000 "this host"
expect blocked "$mine" 8000 "this host, another of its addresses"
was="$(window_until)"; sleep 2
cmd_allow_list add 10.9.9.9:4001 second >/dev/null 2>&1
expect open    9.9.9.9 443 "public web, after an allow-list change during the build"
expect open    10.9.9.9 4001 "the entry added during the build"
[ "$(window_until)" = "$was" ] && ok "the window still ends when it was going to" || bad "the window moved from $was to $(window_until)"
cmd_allow_list rm 10.9.9.9:4001 >/dev/null 2>&1
( write_policy closed; load_rules ) 2>&1 | sed 's/^/      /'
expect blocked 9.9.9.9 443 "public web, window closed"

echo "  the table deleted behind the script's back"
cmd_allow_list add 10.9.9.9:4000 sink >/dev/null 2>&1
nft delete table inet "$NFT_TABLE"
expect blocked 10.9.9.9 4000 "nothing is routed without the table"
expect blocked 9.9.9.9 443 "nothing is routed without the table"
cmd_status | grep -q "is NOT loaded" && ok "status says the table is not loaded" || bad "status: $(cmd_status | sed -n 2p)"

echo "  down"
ip rule add pref "$ROUTE_PREF" from 192.0.2.2 lookup main || exit 9
( boundary_down ) 2>&1 | sed 's/^/      /'
ip link show artex0 >/dev/null 2>&1 && bad "the tap is still there" || ok "the tap is gone"
nft list tables | grep -q "$NFT_TABLE" && bad "the table is still there" || ok "the table is gone"
ip rule | grep -q "^$ROUTE_PREF:.*iif $TAP" && bad "the routing rule is still there" || ok "the routing rule is gone"
ip rule | grep -q "^$ROUTE_PREF:.*from 192\.0\.2\.2 " && ok "down kept the host's routing rule" || bad "down removed the host's routing rule"
iptables -S FORWARD 2>/dev/null | grep -q artex-sbx && bad "iptables rules are still there" || ok "no iptables rule is left"
[ "$(cat /proc/sys/net/ipv4/ip_forward)" = "$forwarding_before" ] && ok "forwarding is $forwarding_before, as it was" \
  || bad "forwarding was $forwarding_before and is $(cat /proc/sys/net/ipv4/ip_forward)"

[ "$(cat /proc/sys/net/ipv4/conf/all/src_valid_mark)" = "$srcmark_before" ] && ok "src_valid_mark is $srcmark_before, as it was" \
  || bad "src_valid_mark was $srcmark_before and is $(cat /proc/sys/net/ipv4/conf/all/src_valid_mark)"

echo "  $fails failed"
[ "$fails" -eq 0 ]
