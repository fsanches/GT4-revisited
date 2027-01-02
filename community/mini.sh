#!/usr/bin/env bash
set -euo pipefail
. /etc/os-release
echo "Servidor: $(hostname) — $PRETTY_NAME"
case "$ID:${VERSION_CODENAME:-}" in
  ubuntu:jammy|ubuntu:noble|ubuntu:resolute|debian:bookworm|debian:trixie) ;;
  *) echo "Distribuição não prevista. Envie a linha acima."; exit 1;;
esac
sudo -v
installed() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'; }
if ! command -v docker >/dev/null; then
  for p in docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc; do
    if installed "$p"; then echo "Conflito: $p. Nenhum pacote removido."; exit 1; fi
  done
  if grep -qs 'download.docker.com' /etc/apt/sources.list /etc/apt/sources.list.d/*; then
    echo 'Fonte Docker existente. Verifique antes de continuar.'; exit 1
  fi
  sudo apt-get update
  sudo apt-get install -y --no-remove ca-certificates curl git python3 iproute2
  tmpdir=$(mktemp -d)
  trap 'rm -rf "$tmpdir"' EXIT
  curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o "$tmpdir/docker.asc"
  sudo install -d -m 0755 /etc/apt/keyrings
  sudo install -m 0644 "$tmpdir/docker.asc" /etc/apt/keyrings/gt4-docker.asc
  sudo tee /etc/apt/sources.list.d/gt4-docker.sources >/dev/null <<END
Types: deb
URIs: https://download.docker.com/linux/$ID
Suites: $VERSION_CODENAME
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/gt4-docker.asc
END
  sudo apt-get update
  sudo apt-get install -y --no-remove docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo systemctl enable --now docker
elif ! docker compose version >/dev/null 2>&1; then
  sudo apt-get update
  if installed docker-ce; then sudo apt-get install -y --no-remove docker-compose-plugin
  elif installed docker.io && [[ $ID == ubuntu ]]; then sudo apt-get install -y --no-remove docker-compose-v2
  else echo 'Docker existente sem Compose. Verifique a origem.'; exit 1; fi
fi
if ! docker info >/dev/null 2>&1; then
  sudo docker info >/dev/null
  wrap=$(mktemp -d)
  trap 'rm -rf "$wrap" "${tmpdir:-}"' EXIT
  cat > "$wrap/docker" <<'END'
#!/bin/sh
exec sudo --preserve-env=COMMUNITY_NAME,COMMUNITY_DIR /usr/bin/docker "$@"
END
  chmod 700 "$wrap/docker"
  export PATH="$wrap:$PATH"
fi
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
sed 's/--build \/build -j 2/--build \/build -j 1/' tools/gt3r-relay/Dockerfile > Dockerfile.brisbane
grep -F -- '--build /build -j 1' Dockerfile.brisbane >/dev/null
cat > compose.brisbane.tmp <<'YAML'
services:
  relay:
    build:
      dockerfile: Dockerfile.brisbane
    cpus: 0.50
    mem_limit: 256m
YAML
if [ -e compose.override.yaml ]; then
  cmp compose.brisbane.tmp compose.override.yaml || { echo 'Override local preservado'; exit 1; }
  rm compose.brisbane.tmp
else
  mv compose.brisbane.tmp compose.override.yaml
fi
docker compose config --format json | python3 -c 'import json,sys
service=json.load(sys.stdin)["services"]["relay"]
assert float(service["cpus"])==0.5 and int(service["mem_limit"])==268435456
p=service["ports"]
assert len(p)==1 and p[0]["host_ip"]==sys.argv[1] and p[0]["protocol"]=="udp" and str(p[0]["published"])=="47631"' "$addr"
args=()
if [ ! -f .community/server/rules.ini ]; then args=(--games gt4); fi
python3 tools/gt3r-relay/admin.py start "Brisbane GT4" "${args[@]}"
docker compose ps
docker stats --no-stream "$(docker compose ps -q relay)"
docker compose logs --tail=20 relay
docker compose port --protocol udp relay 47631 | grep -Fx "$addr:47631"
echo "Online battle > Relay server > Add server: $addr:47631"
echo "Parar: cd $PWD && docker compose down"
