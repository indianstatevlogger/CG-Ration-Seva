#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
python3 - "$root/CG-Ration-Seva-V4-Source.zip" <<'PY'
import sys
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as zipped:
    for path in zipped.namelist():
        if not path.endswith(('.java', '.kt')):
            continue
        source = zipped.read(path)
        assert b'setAppVerificationDisabledForTesting' not in source, path
        assert b'setAutoRetrievedSmsCodeForPhoneNumber' not in source, path

    activity = zipped.read('CG-Ration-Seva/app/src/main/java/com/dhurve/cgrationseva/AccountActivity.java')
    for contract in (b'.setActivity(AccountActivity.this)', b'PhoneAuthProvider.verifyPhoneNumber(',
                     b'user.linkWithCredential(', b'user.getIdToken(true)', b'registration.commit()'):
        assert contract in activity, contract
    print('The Android app uses Firebase app verification, verified credential linking, and authenticated registration.')
PY
