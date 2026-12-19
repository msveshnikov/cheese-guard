#!/bin/sh
# Installs the Godot Android gradle build template into android/build (gitignored) and patches it for the
# aarch64 build server: Debian aapt2 instead of the x86 one from Maven, build-tools 36.1.0 everywhere
# (the AGP default 35.0.0 is a broken stub in ~/Android/Sdk). `godot --install-android-build-template`
# hangs in headless mode, so the template zip is unpacked by hand.
set -e
cd "$(dirname "$0")/.."
T="$HOME/.local/share/godot/export_templates/4.8.stable/android_source.zip"
rm -rf android/build
mkdir -p android/build
unzip -q -o "$T" -d android/build
printf "4.8.stable" > android/.build_version
touch android/build/.gdignore
echo "android.aapt2FromMavenOverride=/usr/bin/aapt2" >> android/build/gradle.properties
for f in android/build/dataLib/build.gradle android/build/fusedDepsLib/build.gradle; do
  grep -q "buildToolsVersion" "$f" || sed -i 's/^\(\s*\)compileSdk = versions.compileSdk/&\n\1buildToolsVersion = versions.buildTools/' "$f"
done
# Debian aapt2 2.19 cannot read the android-35/36 platform jars: compile and target SDK 34 here
# (a Google Play build needs SDK 35+: build that one on a regular PC with the stock template)
sed -i 's/compileSdk         : [0-9]*,/compileSdk         : 34,/; s/targetSdk          : [0-9]*,/targetSdk          : 34,/' android/build/config.gradle
echo "android/build ready"
