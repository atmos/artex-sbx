#!/usr/bin/env bash
# Real guest backup/restore scripts and PostgreSQL, with Compose and sudo replaced.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
docker run --rm --network none --user postgres -i -v "$here:/repo:ro" \
  --entrypoint bash postgres:16 -s <<'TEST'
set -euo pipefail
export HOME=/tmp/guest PGDATA=/tmp/pgdata PGHOST=/tmp PGUSER=artex
mkdir -p "$HOME/artex"/{data,keys,skills}
initdb -U artex -A trust >/dev/null
pg_ctl start -o '-k /tmp -h ""' -l /tmp/pglog
trap 'pg_ctl stop' EXIT
createdb artex
psql -d artex -c 'CREATE TABLE example (v int); INSERT INTO example VALUES (1)'
echo first > "$HOME/artex/data/config.json"
echo first > "$HOME/artex/keys/secret.key"
sed '$d' /repo/bin/artex-sbx > /tmp/sbx
source /tmp/sbx
cat > /tmp/stubs <<'STUBS'
sudo() {
  [ "$1" = -n ] || fail "unexpected sudo arguments"
  shift
  case "$*" in
    "docker compose exec -T postgres "*)
      shift 5
      [ "$1" != "${reject:-}" ] || return 1 ;;
    "docker compose stop "*|"docker compose up "*|"docker ps "*|"docker network ls "*) return 0 ;;
    "mv keys "*) [ "${reject:-}" != keys ] || return 1 ;;
    "tar "*|"mv "*|"rm "*) ;;
    *) fail "unexpected command: $*" ;;
  esac
  "$@"
}
STUBS
run() {
  local script="$1"; shift
  bash -c "$G_COMMON"$'source /tmp/stubs\n'"$script" -- "$@"
}
run "$G_BACKUP" hot "$ARTEX_REF" > /tmp/good.tar
psql -d artex -c 'UPDATE example SET v = 2'
echo second > "$HOME/artex/data/config.json"
echo second > "$HOME/artex/keys/secret.key"
check() {
  [ "$(psql -d artex -Atc 'SELECT v FROM example')" = "$1" ]
  [ "$(cat "$HOME/artex/data/config.json")" = "$2" ]
  [ "$(cat "$HOME/artex/keys/secret.key")" = "$2" ]
  [ "$(psql -d postgres -Atc "SELECT count(*) FROM pg_database WHERE datname LIKE 'artex_%'")" = 0 ]
}
mkdir /tmp/broken
for fault in db.dump files.tar pg_dump keys psql; do
  case "$fault" in
    db.dump|files.tar)
      tar -C /tmp/broken -xf /tmp/good.tar
      echo invalid > "/tmp/broken/$fault"
      tar -C /tmp/broken -cf /tmp/input.tar db.dump files.tar MANIFEST ;;
    *) cp /tmp/good.tar /tmp/input.tar ;;
  esac
  if reject="$fault" run "$G_RESTORE" /tmp/input.tar 2>/tmp/errors; then
    die "restore succeeded despite $fault failure"
  fi
  cat /tmp/errors
  check 2 second
  echo "ok    $fault failure kept the current database and files"
done
dir="$(run "$G_RESTORE" /tmp/good.tar | value replaced)"
check 1 first
[ "$(cat "$dir/data/config.json")" = second ]
createdb saved
pg_restore -d saved --exit-on-error "$dir/db.dump"
[ "$(psql -d saved -Atc 'SELECT v FROM example')" = 2 ]
echo "ok    restore round trip and recovery copy"
TEST
