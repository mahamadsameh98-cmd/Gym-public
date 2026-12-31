#!/usr/bin/env bash
# The device run, as one script.
#
# The emulator action runs each line of its `script:` in its own shell, so a
# failure flag cannot survive from one line to the next: the first version of
# this job ended with `exit $FAIL` in a shell where FAIL had never been set, and
# reported green while two tests had failed. One script, one exit code.
set -uo pipefail

FAIL=0
run() {
  echo "== $*"
  "$@" || FAIL=1
}

adb devices || true

# The harness first: if a two-line test cannot run on this device, nothing about
# the app can be judged here.
run timeout 600 flutter test integration_test/smoke_test.dart -d emulator-5554
adb logcat -d -t 200 | tail -60 || true

# The app opens, and the on-device recogniser reads a printed sheet. No Firebase
# on this path: the device's own store is the app's default, and an emulator has
# no Play Integrity to attest with.
run timeout 900 flutter test integration_test/ocr_flow_test.dart -d emulator-5554 \
  --dart-define=FIREBASE_ACCOUNTS=false
adb logcat -d -t 400 | tail -120 || true

# The model, from inside the app, on a device: the one test that opens a real
# socket to Google. A quota answer from Google's side is printed and does not
# fail the run; any other refusal does.
run timeout 900 flutter test integration_test/ai_reader_flow_test.dart -d emulator-5554
adb logcat -d -t 400 | tail -120 || true

# The database path, against the emulators on the runner.
run timeout 900 flutter test integration_test/ads_flow_test.dart -d emulator-5554 \
  --dart-define=FIREBASE_ACCOUNTS=true \
  --dart-define=EMULATOR_HOST=10.0.2.2 \
  --dart-define=FIRESTORE_PORT=8181 \
  --dart-define=AUTH_PORT=9199

echo "device run: FAIL=$FAIL"
exit "$FAIL"
