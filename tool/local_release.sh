#!/usr/bin/env bash
# Build the release APK on a machine of our own, the way CI builds it.
#
# The workflow is the only place the release has ever been assembled: it creates
# the Android platform, raises the SDK, adds the notification permission, turns
# backups off, unpacks the signing material and passes the version in as a
# define. A bare `flutter build apk` does none of that, and the difference is
# not cosmetic — without the version define the app reports the fallback number,
# and without the signing steps Gradle signs with a throwaway key that Android
# refuses to install over the previous build.
#
# This script is that list, runnable on a laptop. It prints no secret: the
# keystore and its passwords are read from a directory outside the repo,
# ${GYMREACH_KEYSTORE_DIR:-$HOME/.gymreach-signing}, and nothing is echoed but
# the checks. They used to live in android-signing/ inside the repo, which put
# a working signing key in a public repository; that key is retired.
#
#   tool/local_release.sh --check   # everything except the build
#   tool/local_release.sh           # the build too
set -euo pipefail

CHECK_ONLY=0
if [ "${1:-}" = "--check" ]; then
  CHECK_ONLY=1
fi

say() { printf '%s\n' "$*"; }
fail() { printf 'FAILED: %s\n' "$*" >&2; exit 1; }

say "== toolchain"
command -v flutter >/dev/null || fail 'flutter is not on PATH'
command -v java >/dev/null || fail 'java is not on PATH'
java -version 2>&1 | head -n1 | sed 's/^/   /'
JAVA_MAJOR="$(java -version 2>&1 | head -n1 | sed -n 's/.*version "\([0-9]*\).*/\1/p')"
[ -n "$JAVA_MAJOR" ] || fail 'could not read the java version'
[ "$JAVA_MAJOR" -ge 17 ] \
  || fail "java $JAVA_MAJOR on PATH: Gradle builds this project with 17"
say "   java major: $JAVA_MAJOR"
flutter --version 2>&1 | head -n1 | sed 's/^/   /'
ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[ -n "$ANDROID_HOME" ] || fail 'ANDROID_HOME / ANDROID_SDK_ROOT is not set'
[ -d "$ANDROID_HOME" ] || fail "Android SDK not found at $ANDROID_HOME"
say "   sdk: $ANDROID_HOME"
AAPT="$(find "$ANDROID_HOME/build-tools" -type f -name 'aapt2' 2>/dev/null | sort | tail -n1 || true)"
[ -n "$AAPT" ] || fail 'no aapt2 in the SDK build-tools'
say "   aapt2: $AAPT"

say "== the version the build will claim"
VERSION="$(sed -n 's/^version: *//p' pubspec.yaml | cut -d+ -f1)"
[ -n "$VERSION" ] || fail 'pubspec.yaml has no version line'
grep -q "defaultValue: '$VERSION'" lib/app_version.dart \
  || fail "app_version.dart does not fall back to $VERSION"
say "   pubspec: $VERSION"
SUBJ="$(git log -1 --pretty=%s)"
CLAIM="$(printf '%s' "$SUBJ" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
if [ -n "$CLAIM" ] && [ "$CLAIM" != "$VERSION" ]; then
  fail "the commit subject claims $CLAIM but pubspec says $VERSION"
fi
say "   commit subject: ${CLAIM:-no version in it}"

say "== the manifest CI would produce"
python3 - <<'PY'
import re, sys
path = 'android/app/src/main/AndroidManifest.xml'
xml = open(path).read()
changed = False
for attr, value in (('allowBackup', 'false'), ('fullBackupContent', 'false')):
    if re.search(r'android:%s="[^"]*"' % attr, xml):
        new = re.sub(r'android:%s="[^"]*"' % attr,
                     'android:%s="%s"' % (attr, value), xml)
    else:
        new = xml.replace('<application',
                          '<application\n        android:%s="%s"' % (attr, value), 1)
    if new != xml:
        changed = True
        xml = new
if 'android.permission.POST_NOTIFICATIONS' not in xml:
    xml = xml.replace(
        '<application',
        '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />\n    <application',
        1)
    changed = True
if 'android:allowBackup="false"' not in xml:
    print('allowBackup is not false'); sys.exit(1)
if 'android:fullBackupContent="false"' not in xml:
    print('fullBackupContent is not false'); sys.exit(1)
if changed:
    open(path, 'w').write(xml)
print('   allowBackup=false, fullBackupContent=false, notification permission present')
print('   manifest rewritten by this run' if changed else '   manifest already as CI wants it')
PY

say "== the signing material"
KEYS="${GYMREACH_KEYSTORE_DIR:-$HOME/.gymreach-signing}"
[ -f "$KEYS/key.properties" ] || fail "key.properties is missing from $KEYS"
[ -f "$KEYS/upload-keystore.b64" ] || fail "upload-keystore.b64 is missing from $KEYS"
STORE="$(sed -n 's/^storeFile=//p' "$KEYS/key.properties")"
[ -n "$STORE" ] || fail 'key.properties names no storeFile'
base64 -d "$KEYS/upload-keystore.b64" > "android/app/$(basename "$STORE")"
head -c 4 "android/app/$(basename "$STORE")" | od -An -tx1 | grep -q 'fe ed fe ed\|30 82' \
  || fail 'the decoded keystore is not a keystore'
cp "$KEYS/key.properties" android/key.properties
say "   keystore decoded to android/app/$(basename "$STORE"), key.properties in place"

# The workflow deletes both at the end of its job, and so does this: a copy of
# the signing material left in the tree is a copy of the signing material.
cleanup_signing() {
  rm -f "android/app/$(basename "$STORE")" android/key.properties
}
if [ "$CHECK_ONLY" -eq 1 ]; then
  cleanup_signing
  say "   the copies this check made were removed again"
  say "== check only: the build was not run"
  exit 0
fi
trap cleanup_signing EXIT

say "== build"
flutter build apk --release \
  --target-platform android-arm64 \
  --dart-define=APP_VERSION="$VERSION" \
  --dart-define=FIREBASE_ACCOUNTS=true \
  --dart-define=OWNER_BOOTSTRAP=

APK="$(find build -type f -name '*-release.apk' | head -n1)"
[ -n "$APK" ] || fail 'no release APK was produced'

say "== what the APK actually carries"
"$AAPT" dump xmltree --file AndroidManifest.xml "$APK" > /tmp/packaged-manifest.txt
python3 - <<'PY'
import re, sys
text = open('/tmp/packaged-manifest.txt').read()
ok = True
for name in ('allowBackup', 'fullBackupContent'):
    lines = [l.strip() for l in text.splitlines() if name in l]
    good = [l for l in lines if re.search(r'false|0x0\b', l)]
    print('   %s: %s' % (name, 'false' if good else 'NOT FALSE'))
    ok = ok and bool(good)
sys.exit(0 if ok else 1)
PY
say "   apk: $APK"
say "   sha256: $(sha256sum "$APK" | cut -d' ' -f1)"
