#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
zipfile="$root/CG-Ration-Seva-V4-Source.zip"
unzip -p "$zipfile" '*/BroadcastReadState.java' > "$scratch/BroadcastReadState.java"
cat > "$scratch/BroadcastReadStateTest.java" <<'JAVA'
package com.dhurve.cgrationseva;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;
final class BroadcastReadStateTest {
    public static void main(String[] args) {
        Set<String> read = new HashSet<>();
        Runnable verify = () -> {
            int count = BroadcastReadState.unread(Arrays.asList("first", "first", "second"), read::contains);
            assert count == (read.contains("first") ? 1 : 2);
        };
        verify.run();
        read.add("first");
        verify.run();
        read.remove("first");
        verify.run();
    }
}
JAVA
javac -d "$scratch" "$scratch/BroadcastReadState.java" "$scratch/BroadcastReadStateTest.java"
java -ea -cp "$scratch" com.dhurve.cgrationseva.BroadcastReadStateTest
python3 - "$zipfile" <<'PY'
import sys
from zipfile import ZipFile
with ZipFile(sys.argv[1]) as archive:
    root = 'CG-Ration-Seva/app/src/main/'
    manifest = archive.read(root + 'AndroidManifest.xml').decode()
    service = archive.read(root + 'java/com/dhurve/cgrationseva/RasanPushService.java').decode()
    activity = archive.read(root + 'java/com/dhurve/cgrationseva/MainActivity.java').decode()
    assert 'POST_NOTIFICATIONS' in manifest
    assert 'android:name=".RasanPushService" android:exported="false"' in manifest
    assert 'firebase_messaging_auto_init_enabled" android:value="false"' in manifest
    assert 'requestPermissions' in activity
    assert 'recipientUid' in service and 'Source.SERVER' in service
    assert 'seen.getBoolean(delivery, false)' in service
    assert 'VISIBILITY_PRIVATE' in service
print('Unread counts, duplicates, notification permission and push safety wiring passed.')
PY
