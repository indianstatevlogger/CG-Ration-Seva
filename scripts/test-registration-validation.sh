#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
src=CG-Ration-Seva/app/src/main/java/com/dhurve/cgrationseva/RegistrationValidation.java
unzip -p "$root/CG-Ration-Seva-V4-Source.zip" "$src" > "$scratch/RegistrationValidation.java"
unzip -p "$root/CG-Ration-Seva-V4-Source.zip" "${src%/*}/DistrictPickerLayout.java" > "$scratch/DistrictPickerLayout.java"
cat > "$scratch/RegistrationTest.java" <<'JAVA'
package com.dhurve.cgrationseva;

public class RegistrationTest {
    public static void main(String[] args) {
        for (String prefix : new String[]{"6", "7", "8", "9"}) {
            check(RegistrationValidation.mobile(prefix + "123456789"));
        }
        for (String invalid : new String[]{"", "1234567890", "987654321", "98765432100",
                "+919876543210", "98765 43210", "98765432x0", "९८७६५४३२१०"}) {
            check(!RegistrationValidation.mobile(invalid));
        }
        check(RegistrationValidation.acceptsDigits("9876543210", 0, 10, 0, 10));
        check(!RegistrationValidation.acceptsDigits("1", 0, 1, 10, 10));
        check(!RegistrationValidation.acceptsDigits("98765432100", 0, 11, 0, 10));
        check(!RegistrationValidation.acceptsDigits("+919876543210", 0, 13, 0, 10));
        check(!RegistrationValidation.acceptsDigits("abc", 0, 3, 0, 10));
        check(RegistrationValidation.acceptsDigits("", 0, 0, 9, 10));
        check(RegistrationValidation.DISTRICTS.size() == 33);
        check(new java.util.HashSet<>(RegistrationValidation.DISTRICTS).size() == 33);
        check(!RegistrationValidation.district("Unknown"));
        check(!RegistrationValidation.name("   "));
        String mobile = "9876543210";
        String email = "citizen@gmail.com";
        check(RegistrationValidation.canSubmit("Citizen", mobile, "Raipur", email, true));
        check(!RegistrationValidation.canSubmit("", mobile, "Raipur", email, true));
        check(!RegistrationValidation.canSubmit("Citizen", mobile, "", email, true));
        check(!RegistrationValidation.canSubmit("Citizen", mobile, "Raipur", "", true));
        check(!RegistrationValidation.canSubmit("Citizen", mobile, "Raipur", email, false));
        check(!RegistrationValidation.canSubmit("Citizen", mobile, "Raipur", "person@example.test", true));
        for (int[] screen : new int[][] {{320, 480}, {360, 640}, {412, 915}, {640, 320}, {800, 1280}}) {
            check(DistrictPickerLayout.width(screen[0]) <= screen[0] - 32);
            check(DistrictPickerLayout.width(screen[0]) <= 440);
            check(DistrictPickerLayout.height(screen[1]) <= screen[1] - 24);
            check(DistrictPickerLayout.height(screen[1]) <= 560);
            check(DistrictPickerLayout.height(screen[1]) > 200);
        }
        System.out.println("Registration validation tests passed.");
    }

    private static void check(boolean ok) {
        if (!ok) throw new AssertionError("Registration validation failed");
    }
}
JAVA
"${JAVA_HOME:+$JAVA_HOME/bin/}javac" -d "$scratch" "$scratch/"*.java
"${JAVA_HOME:+$JAVA_HOME/bin/}java" -cp "$scratch" com.dhurve.cgrationseva.RegistrationTest
