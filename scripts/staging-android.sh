#!/usr/bin/env bash
set -euo pipefail
umask 077

usage() {
  printf '%s\n' 'Usage: staging-android.sh fingerprint KEYSTORE' \
    '       staging-android.sh build KEYSTORE PROJECT_ID GOOGLE_SERVICES_JSON OUTPUT_APK'
  exit 2
}

[[ $# -ge 2 ]] || usage
mode=$1
keystore=$2
[[ -n "${STAGING_STORE_PASSWORD:-}" ]] || { echo 'Set STAGING_STORE_PASSWORD through the build environment.' >&2; exit 2; }
keytool_bin="${JAVA_HOME:+$JAVA_HOME/bin/}keytool"
alias_name=cgrs-staging
if [[ $mode == fingerprint && $# == 2 ]]; then
  if [[ ! -f $keystore ]]; then
    "$keytool_bin" -genkeypair -keystore "$keystore" -storetype PKCS12 \
      -storepass:env STAGING_STORE_PASSWORD -keypass:env STAGING_STORE_PASSWORD \
      -alias "$alias_name" -keyalg RSA -keysize 2048 -validity 3650 \
      -dname 'CN=CG Ration Seva Staging'
  fi
  LC_ALL=C "$keytool_bin" -list -v -keystore "$keystore" \
    -storepass:env STAGING_STORE_PASSWORD -alias "$alias_name" | grep -E 'SHA1:|SHA256:'
  exit
fi

[[ $mode == build && $# == 5 && -f $keystore ]] || usage
project=$3
config=$4
output=$5
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
unzip -q "$root/CG-Ration-Seva-V4-Source.zip" -d "$scratch"

LC_ALL=C "$keytool_bin" -list -v -keystore "$keystore" -storepass:env STAGING_STORE_PASSWORD \
  -alias "$alias_name" > "$scratch/certificate"
python3 - "$scratch/CG-Ration-Seva" "$project" "$config" "$scratch/certificate" <<'PY'
import json
from pathlib import Path
import re
import sys

source, project, config, certificate = sys.argv[1:]
root = Path(source)
if not re.fullmatch(r'[a-z][a-z0-9-]{4,28}[a-z0-9]', project) or project == 'cg-ration-seva':
    sys.exit('Supply the Firebase staging project ID. Production is forbidden.')
config_bytes = Path(config).read_bytes()
staging = json.loads(config_bytes)
production = json.loads((root / 'app/google-services.json').read_bytes())
if (staging['project_info']['project_id'] != project
        or str(staging['project_info']['project_number']) == str(production['project_info']['project_number'])):
    sys.exit('Firebase config does not match a separate staging project.')

package = 'com.dhurve.cgrationseva.staging'
fingerprint = re.search(r'SHA1:\s*([0-9A-F:]+)', Path(certificate).read_text())
if fingerprint is None:
    sys.exit('Could not read the staging signer certificate.')
sha1 = fingerprint[1].replace(':', '').lower()
clients = [c for c in staging.get('client', [])
           if c['client_info'].get('android_client_info', {}).get('package_name') == package]
if len(clients) != 1:
    sys.exit(f'Firebase config must contain exactly one Android app for {package}.')
oauth_clients = clients[0].get('oauth_client', [])
if not any(c.get('client_type') == 3 for c in oauth_clients):
    sys.exit('Enable Google sign-in and download the updated Firebase Android config.')
if not any(c.get('client_type') == 1
           and c.get('android_info', {}).get('package_name') == package
           and c['android_info'].get('certificate_hash', '').lower() == sha1
           for c in oauth_clients):
    sys.exit('The staging signer SHA-1 must be registered before downloading the Firebase config.')

def replace(relative, old, new, occurrences=1):
    path = root / relative
    text = path.read_text()
    if text.count(old) != occurrences:
        sys.exit(f'Staging substitution needs review in {relative}.')
    path.write_text(text.replace(old, new))

replace('app/build.gradle', "applicationId 'com.dhurve.cgrationseva'", f"applicationId '{package}'")
replace('app/src/main/AndroidManifest.xml', 'android:label="CG Ration Seva"',
        'android:label="CG Ration Seva Staging"')
replace('app/src/main/AndroidManifest.xml', 'com.dhurve.cgrationseva.pdf', package + '.pdf')
replace('app/src/main/java/com/dhurve/cgrationseva/MainActivity.java',
        'content://com.dhurve.cgrationseva.pdf/', 'content://' + package + '.pdf/', 2)
(root / 'app/google-services.json').write_bytes(config_bytes)
PY

absolute_key=$(realpath -- "$keystore")
(
  cd "$scratch/CG-Ration-Seva"
  CG_KEYSTORE="$absolute_key" CG_STORE_PASSWORD="$STAGING_STORE_PASSWORD" \
    CG_KEY_ALIAS="$alias_name" CG_KEY_PASSWORD="$STAGING_STORE_PASSWORD" \
    "${STAGING_GRADLE:-gradle}" assembleDebug lintDebug --no-daemon
)

build_tools="${ANDROID_HOME:?Set ANDROID_HOME}/build-tools/35.0.0"
apk="$scratch/CG-Ration-Seva/app/build/outputs/apk/debug/app-debug.apk"
"$build_tools/aapt" dump badging "$apk" > "$scratch/badging"
grep -q "^package: name='com.dhurve.cgrationseva.staging'" "$scratch/badging"
grep -q "^application-label:'CG Ration Seva Staging'" "$scratch/badging"
"$build_tools/apksigner" verify --print-certs "$apk" > "$scratch/signature"
expected=$(sed -n 's/.*SHA1:[[:space:]]*//p' "$scratch/certificate" | tr -d ':' | tr 'A-F' 'a-f')
grep -qx "Signer #1 certificate SHA-1 digest: $expected" "$scratch/signature"
"$build_tools/aapt" dump --values resources "$apk" > "$scratch/resources"
grep -A2 'string/project_id:' "$scratch/resources" | grep -Fq ""$project""
install -m 600 -- "$apk" "$output"
sha256sum -- "$output"
