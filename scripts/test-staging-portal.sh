#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
archive="$root/CG-Ration-Seva-V4-Source.zip"
unzip -p "$archive" '*/PortalPolicy.java' > "$scratch/PortalPolicy.java"
for source in PortalRoutes ServiceGuide; do
    unzip -p "$archive" "*/$source.java" > "$scratch/$source.java"
done
cat > "$scratch/PortalPolicyTest.java" <<'JAVA'
package com.dhurve.cgrationseva;

final class PortalPolicyTest {
    public static void main(String[] args) {
        String search = PortalPolicy.PUBLIC_SEARCH;
        assert PortalPolicy.publicSearch(search);
        assert PortalPolicy.publicSearch(PortalPolicy.PUBLIC_SEARCH_FORM);
        assert PortalPolicy.PUBLIC_SEARCH_FORM.equals(search + "#form1");
        String[] expectedPaths = {"/login/aadhar-login", "/login/ration-card-login",
            "/login/authority-aadhar-login", "/login/mobile-login", "/login/id-login",
            "/login/fps-card-login", "/login/fps-id-login", "/fps-new-user-registration"};
        PortalRoutes.Entry[] routes = PortalRoutes.Entry.values();
        assert routes.length == expectedPaths.length;
        for (int i = 0; i < routes.length; i++) {
            assert routes[i].url.equals(PortalRoutes.BASE + expectedPaths[i]);
            assert PortalPolicy.smartPds(routes[i].url);
            assert PortalRoutes.focusAllowed(routes[i].url);
        }
        assert PortalRoutes.focusAllowed(PortalRoutes.TRACK);
        assert !PortalRoutes.focusAllowed(PortalRoutes.TRACK + "?unexpected=true");
        assert !PortalRoutes.focusAllowed(search);
        assert ServiceGuide.values().length == 8;
        assert ServiceGuide.forCatalog("new-ration-card", false) != null;
        assert ServiceGuide.forCatalog("unknown", false) == null;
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
javac -d "$scratch" "$scratch"/*.java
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
    assert 'portal(PortalPolicy.PUBLIC_SEARCH_FORM)' in main
    assert 'addJavascriptInterface' not in main
    assert 'PortalRoutes.focusAllowed(address)' in main
    assert 'consent.isChecked()) requestService' in account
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
