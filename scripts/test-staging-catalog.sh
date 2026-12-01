#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
unzip -p "$root/CG-Ration-Seva-V4-Source.zip" '*/CatalogDisplay.java' > "$scratch/CatalogDisplay.java"
cat > "$scratch/CatalogDisplayTest.java" <<'JAVA'
package com.dhurve.cgrationseva;

final class CatalogDisplayTest {
    public static void main(String[] args) {
        assert CatalogDisplay.isRationCardPdf("duplicate", "  RATION CARD  PDF Download ");
        assert CatalogDisplay.isRationCardPdf("ration-card-pdf", null);
        assert !CatalogDisplay.isRationCardPdf("other", "Member Addition");
        assert CatalogDisplay.hideDuplicatePdf(true, true, 50L);
        assert !CatalogDisplay.hideDuplicatePdf(true, true, 30L);
        assert !CatalogDisplay.hideDuplicatePdf(true, false, 50L);
        assert !CatalogDisplay.hideDuplicatePdf(false, true, 50L);
    }
}
JAVA
javac -d "$scratch" "$scratch/CatalogDisplay.java" "$scratch/CatalogDisplayTest.java"
java -ea -cp "$scratch" com.dhurve.cgrationseva.CatalogDisplayTest
echo 'Staging catalog display tests passed.'
