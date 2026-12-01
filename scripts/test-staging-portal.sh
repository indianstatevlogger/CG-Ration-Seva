#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
archive="$root/CG-Ration-Seva-V4-Source.zip"
unzip -p "$archive" '*/PortalPolicy.java' > "$scratch/PortalPolicy.java"
cat > "$scratch/PortalPolicyTest.java" <<'JAVA'
package com.dhurve.cgrationseva;

final class PortalPolicyTest {
    public static void main(String[] args) {
        String search = PortalPolicy.PUBLIC_SEARCH;
        assert PortalPolicy.publicSearch(search);
        assert !PortalPolicy.smartPds(search);
        assert !PortalPolicy.publicSearch(search.replace("https:", "http:"));
        assert !PortalPolicy.publicSearch(search.replace("fcs.cg.gov.in", "fcs.cg.gov.in.example.test"));
        assert !PortalPolicy.publicSearch(search.replace("fcs.cg.gov.in", "fcs.cg.gov.in@example.test"));
        assert !PortalPolicy.publicSearch(search.replace("fcs.cg.gov.in", "fcs.cg.gov.in:8443"));
        assert !PortalPolicy.publicSearch(search + "?number=synthetic");
        assert !PortalPolicy.publicSearch(search + "#fragment");
        assert !PortalPolicy.publicSearch(search.replace("OldRCSearch.aspx", "other.aspx"));
        assert PortalPolicy.publicOrigin("https://fcs.cg.gov.in/favicon.ico");
        assert !PortalPolicy.publicOrigin("https://cg.smartpds.nic.in/login");
        assert PortalPolicy.smartPds("https://cg.smartpds.nic.in/login");
        assert !PortalPolicy.smartPds("https://example.test/cg.smartpds.nic.in");
        assert !PortalPolicy.smartPds(null);
    }
}
JAVA
javac -d "$scratch" "$scratch/PortalPolicy.java" "$scratch/PortalPolicyTest.java"
java -ea -cp "$scratch" com.dhurve.cgrationseva.PortalPolicyTest
python3 - "$archive" <<'PY'
import sys
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as archive:
    prefix = 'CG-Ration-Seva/app/src/main/'
    java = prefix + 'java/com/dhurve/cgrationseva/'
    main = archive.read(java + 'MainActivity.java').decode()
    account = archive.read(java + 'AccountActivity.java').decode()
    dialogs = archive.read(java + 'PremiumDialogs.java').decode()
    appearance = archive.read(java + 'Appearance.java').decode()
    navigation = archive.read(java + 'BottomNavigation.java').decode()
    assert 'if (!openingPublic && !accessGranted)' in main
    assert 'portal(PortalPolicy.PUBLIC_SEARCH)' in main
    assert 'settings.setJavaScriptEnabled(!openingPublic)' in main
    assert 'settings.setDomStorageEnabled(!openingPublic)' in main
    assert 'web != null && !publicPortal ? web : parked' in main
    assert 'accessGranted = customerProfile != null && AccountActivity.isApproved(customerProfile)' in main
    assert 'if (user == null) {\n   add(content,button(tr("Login / Register"' in main
    assert 'customerProfile.getBoolean("emailVerified")' in main
    assert 'new AlertDialog.Builder' not in main + account
    assert 'R.style.RasanDialogDark : R.style.RasanDialogLight' in dialogs
    assert 'clearPortalData(this' in account and 'auth.signOut()' in account
    assert 'getSharedPreferences("appearance", Context.MODE_PRIVATE)' in appearance
    assert 'putBoolean("dark",!appearance.dark()).apply()' in main
    assert 'putBoolean("hindi",!appearance.hindi()).apply()' in main
    assert 'BottomNavigation.create' in main and 'BottomNavigation.create' in account
    for label in ['Home','Services','Wallet','Help','Profile']:
        assert '"' + label + '"' in navigation
    for path in ['res/mipmap-anydpi-v26/rasan_launcher.xml', 'res/drawable/ic_search.xml',
                 'res/values/branding.xml']:
        assert prefix + path in archive.namelist()
print('Portal allowlist, guest and approval gates, dialog and launcher wiring tests passed.')
PY
