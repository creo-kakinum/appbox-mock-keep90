#!/usr/bin/env bash
# flutter create が作った android/ を、要件（Android 10以降）とFirebase利用に合わせて調整する
set -euo pipefail
G=android/app/build.gradle.kts
[ -f "$G" ] || G=android/app/build.gradle
sed -i -E 's/minSdk *= *flutter\.minSdkVersion/minSdk = 29/; s/minSdkVersion +flutter\.minSdkVersion/minSdkVersion 29/' "$G"
M=android/app/src/main/AndroidManifest.xml
grep -q 'android.permission.INTERNET' "$M" || sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$M"
sed -i -E 's/android:label="[^"]*"/android:label="KEEP90 モック"/' "$M"
grep -n "minSdk" "$G" || true
