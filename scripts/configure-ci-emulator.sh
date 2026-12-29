#!/usr/bin/env bash
set -euo pipefail

# android-emulator-runner sets ANDROID_SERIAL before running the test script.
: "${ANDROID_SERIAL:?Expected the CI emulator serial}"
[[ $ANDROID_SERIAL == emulator-* ]] || { echo "Expected an Android emulator" >&2; exit 1; }

device_settings() {
  timeout -k 2s 5s adb -s "$ANDROID_SERIAL" shell settings "$@"
}

# Android can report boot completion before the settings service is stable.
apply_setting() {
  local namespace=$1 key=$2 value=$3 actual attempt
  local attempts=5

  for ((attempt = 1; attempt <= attempts; attempt++)); do
    if device_settings put "$namespace" "$key" "$value" &&
       actual=$(device_settings get "$namespace" "$key"); then
      actual=${actual%$'\r'}
      if [[ $actual == "$value" || ( $value == 0.0 && $actual == 0 ) ]]; then
        echo "Verified $key=$actual (attempt $attempt)"
        return 0
      fi
      echo "$key returned '$actual', expected '$value' (attempt $attempt)" >&2
    else
      echo "ADB exited with $? while configuring $key (attempt $attempt)" >&2
    fi
    if (( attempt < attempts )); then
      sleep 2
    fi
  done

  echo "::error::Could not verify $key on $ANDROID_SERIAL after $attempts attempts"
  return 1
}

apply_setting global window_animation_scale 0.0
apply_setting global transition_animation_scale 0.0
apply_setting global animator_duration_scale 0.0
apply_setting secure stylus_handwriting_enabled 0
