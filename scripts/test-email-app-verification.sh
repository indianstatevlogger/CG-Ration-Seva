#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
python3 - "$root/CG-Ration-Seva-V4-Source.zip" <<'PYTHON'
import sys
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as zipped:
    activity = zipped.read('CG-Ration-Seva/app/src/main/java/com/dhurve/cgrationseva/AccountActivity.java')
    for removed in (b'PhoneAuthProvider', b'Send SMS Code', b'Email Verification OTP',
                    b'sendRegistrationEmailOtp', b'verifyRegistrationEmailOtp', b'batch.commit()', b'getHttpsCallable("registerStagingCustomer")'):
        assert removed not in activity, removed
    for expected in (b'token.getSignInProvider()', b'token.getClaims().get("email_verified")',
                     b'user.getIdToken(true)', b'db.runTransaction(transaction ->', b'transaction.update(counter, "last", next)',
                     b'customerCodeReservations', b'mobileClaims', b'snapshot.getString("registrationCode")',
                     b'Continue to portal services'):
        assert expected in activity, expected
    print('Registration uses verified Google identity and keeps mobile as contact information.')
PYTHON
