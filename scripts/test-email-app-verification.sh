#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
python3 - "$root/CG-Ration-Seva-V4-Source.zip" <<'PYTHON'
import sys
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as zipped:
    activity = zipped.read('CG-Ration-Seva/app/src/main/java/com/dhurve/cgrationseva/AccountActivity.java')
    for removed in (b'PhoneAuthProvider', b'Send SMS Code', b'Copy phone diagnostic report'):
        assert removed not in activity, removed
    for expected in (b'sendRegistrationEmailOtp', b'verifyRegistrationEmailOtp',
                     b'data.put("mobileVerified", false)', b'batch.commit()'):
        assert expected in activity, expected
    print('Registration uses callable email verification and collects mobile as contact information.')
PYTHON
