#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
source_path=CG-Ration-Seva/app/src/main/java/com/dhurve/cgrationseva/StagingPhoneMode.java
unzip -p "$root/CG-Ration-Seva-V4-Source.zip" "$source_path" > "$scratch/StagingPhoneMode.java"
cat > "$scratch/StagingPhoneModeTest.java" <<'JAVA'
package com.dhurve.cgrationseva;

public final class StagingPhoneModeTest {
    public static void main(String[] args) {
        String stagingPackage = "com.dhurve.cgrationseva.staging";
        String productionPackage = "com.dhurve.cgrationseva";
        String stagingProject = "cg-ration-seva-staging";
        String productionProject = "cg-ration-seva";
        expect(true, stagingPackage, stagingProject, true);
        expect(false, stagingPackage, stagingProject, false);
        expect(false, stagingPackage, productionProject, true);
        expect(false, productionPackage, stagingProject, true);
        expect(false, productionPackage, productionProject, true);
        expect(false, stagingPackage, null, true);
        expect(false, null, stagingProject, true);
        System.out.println("Seven staging-only phone-mode checks passed.");
    }

    private static void expect(boolean expected, String app, String project, boolean debug) {
        if (StagingPhoneMode.useFictionalNumbers(app, project, debug) != expected) {
            throw new AssertionError("Unexpected fictional-phone policy");
        }
    }
}
JAVA
"${JAVA_HOME:+$JAVA_HOME/bin/}javac" -d "$scratch" "$scratch/"*.java
"${JAVA_HOME:+$JAVA_HOME/bin/}java" -cp "$scratch" com.dhurve.cgrationseva.StagingPhoneModeTest
