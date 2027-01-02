#!/usr/bin/env bash
set -euo pipefail
revision=8f66d97d14621972aefb1ba361b0a0c2ebef725e
base="$HOME/gt4-brisbane"
for tool in git docker python3 ip; do command -v "$tool" >/dev/null || { echo "Falta instalar $tool"; exit 1; }; done
docker compose version
docker info >/dev/null
addr=$(python3 - <<'PY'
import ipaddress,subprocess,json,os
wanted=os.getenv('GT4_IP')
if not wanted:
    wanted=json.loads(subprocess.check_output(['ip','-j','route','get','1.1.1.1']))[0]['prefsrc']
ip=ipaddress.IPv4Address(wanted)
assert any(ip in ipaddress.ip_network(n) for n in ['10.0.0.0/8','172.16.0.0/12','192.168.0.0/16']), "Defina GT4_IP com o IPv4 da LAN"
print(ip)
PY
)
mkdir -p -m 700 "$base"
cd "$base"
if [ ! -d server ]; then
  tmp=$(mktemp -d "$base/clone.XXXXXX")
  git init -q "$tmp"
  git -C "$tmp" remote add origin https://github.com/matt-pulsipher/GT3-revisited.git
  git -C "$tmp" fetch --depth=1 origin "$revision"
  git -C "$tmp" checkout -q --detach FETCH_HEAD
  mv -T "$tmp" server
fi
cd server
test "$(git rev-parse HEAD)" = "$revision"
git diff --quiet HEAD --
if [ ! -e .env ]; then
  (umask 077; set -C; printf '%s\n' 'COMPOSE_PROJECT_NAME=gt4brisbane' 'COMMUNITY_NAME="Brisbane GT4"' 'COMMUNITY_DIR=./.community/server' "RELAY_PORT=$addr:47631" > .env)
fi
grep -Fx "RELAY_PORT=$addr:47631" .env >/dev/null || { echo "Confira IP em $PWD/.env"; exit 1; }
unset RELAY_PORT COMMUNITY_DIR COMMUNITY_NAME COMPOSE_PROJECT_NAME COMPOSE_FILE
docker compose config --format json | python3 -c 'import json,sys
p=json.load(sys.stdin)["services"]["relay"]["ports"]
assert len(p)==1 and p[0]["host_ip"]==sys.argv[1] and p[0]["protocol"]=="udp" and str(p[0]["published"])=="47631"' "$addr"
args=()
if [ ! -f .community/server/rules.ini ]; then args=(--games gt4); fi
python3 tools/gt3r-relay/admin.py start "Brisbane GT4" "${args[@]}"
docker compose ps
docker compose logs --tail=20 relay
docker compose port --protocol udp relay 47631 | grep -Fx "$addr:47631"
echo "Online battle > Relay server > Add server: $addr:47631"
echo "Parar: cd $PWD && docker compose down"
