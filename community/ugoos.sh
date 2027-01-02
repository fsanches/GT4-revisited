#!/usr/bin/env bash
set -euo pipefail
umask 077
command -v adb >/dev/null || { echo 'Instale adb no Ubuntu: sudo apt install adb'; exit 1; }
serial=${1:-}
if [ -z "$serial" ]; then
  mapfile -t devices < <(adb devices | awk '$2=="device"{print $1}')
  if [ "${#devices[@]}" != 1 ]; then adb devices -l; echo 'Conecte o Ugoos e passe o identificador como argumento.'; exit 1; fi
  serial=${devices[0]}
fi
d=(adb -s "$serial")
model=$("${d[@]}" shell getprop ro.product.model | tr -d '\r')
brand=$("${d[@]}" shell getprop ro.product.brand | tr -d '\r')
abis=$("${d[@]}" shell getprop ro.product.cpu.abilist | tr -d '\r')
echo "$serial $brand $model $abis"
[[ "$abis" == *arm64-v8a* ]] || { echo 'Precisa de Android 64 bits'; exit 1; }
read -r -p 'Se este dispositivo é o seu Ugoos, digite SIM: ' yes
[[ "$yes" == SIM ]] || exit 1
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
if [ -f "$HOME/GT4R-community-arm64.zip" ]; then
  cp "$HOME/GT4R-community-arm64.zip" build.zip
else
  command -v gh >/dev/null || { echo 'Envie o ZIP pelo SFTP para ~/GT4R-community-arm64.zip ou use gh autenticado.'; exit 1; }
  gh api repos/fsanches/GT4-revisited/actions/artifacts/18456059941/zip >build.zip
fi
echo '1ef3ed25c3ca09ff447f741810725ffdffabf182def76a82e0ec564082d45f12  build.zip' | sha256sum -c -
python3 -m zipfile -e build.zip .
sha256sum -c SHA256SUMS
"${d[@]}" install -r GT4R-community-arm64.apk
"${d[@]}" shell pm path org.gt4revisited.gt4r.debug
