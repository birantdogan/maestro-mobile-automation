#!/usr/bin/env bash
# Run Maestro against an already started Android emulator from WSL.
# Usage: ./scripts/run-maestro.sh [smoke | regression | flow.yaml ... | directory]
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
  echo "Run this script directly instead of sourcing it." >&2
  return 2
fi
set -euo pipefail

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
  cat <<'HELP'
Usage: ./scripts/run-maestro.sh [smoke | regression | flow.yaml ... | directory]
  ./scripts/run-maestro.sh smoke       Run flows tagged smoke.
  ./scripts/run-maestro.sh regression  Run the full suite, including smoke.
  ./scripts/run-maestro.sh             Same as regression.
  ./scripts/run-maestro.sh .maestro/settings-smoke.yaml
  ANDROID_SERIAL=emulator-5556 ./scripts/run-maestro.sh .maestro/

Paths are relative to the project root. Start the emulator first.
Reports and console logs are saved under reports/local/ in a per-run folder.
HELP
  exit 0
fi

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 2
}

# Anchor relative paths to the repository, including when run from scripts/.
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
# Regression and the default both include every flow, even untagged ones.
tag_args=()
if (( $# == 0 )); then
  set -- .maestro/
elif [[ $1 == smoke || $1 == regression ]]; then
  (( $# == 1 )) || die "Use a suite name on its own or pass flow paths."
  if [[ $1 == smoke ]]; then
    tag_args=(--include-tags=smoke)
  fi
  set -- .maestro/
fi
for target in "$@"; do
  [[ $target != -* && ( -d $target || -f $target ) ]] || die "Invalid flow path: $target"
done

if [[ -x $HOME/android-tools/platform-tools/adb ]]; then
  export PATH="$HOME/android-tools/platform-tools:$PATH"
fi
for tool in adb maestro timeout mktemp tee; do
  command -v "$tool" >/dev/null || die "$tool is missing from PATH."
done

device=${ANDROID_SERIAL:-emulator-5554}
export ADB_SERVER_SOCKET="${ADB_SERVER_SOCKET:-tcp:127.0.0.1:5037}"
export MAESTRO_DRIVER_STARTUP_TIMEOUT="${MAESTRO_DRIVER_STARTUP_TIMEOUT:-60000}"
format=${MAESTRO_REPORT_FORMAT:-HTML-DETAILED}
[[ $format == HTML || $format == HTML-DETAILED ]] || die "Choose HTML or HTML-DETAILED."
[[ $device =~ ^emulator-[0-9]+$ ]] || die "Select an emulator using ANDROID_SERIAL=emulator-<port>."

device_shell() {
  timeout -k 2s 5s adb -s "$device" shell "$@" | tr -d '\r'
}

# A successful shell call with value 1 verifies both transport and Android boot.
printf 'Waiting for %s via %s ...\n' "$device" "$ADB_SERVER_SOCKET"
deadline=$((SECONDS + 60))
until boot=$(device_shell getprop sys.boot_completed 2>&1) && [[ $boot == 1 ]]; do
  if (( SECONDS >= deadline )); then
    die "$device is not ready. Check Android Studio and ADB. Last response: ${boot:-none}"
  fi
  sleep 2
done

# Keep temporary driver APKs off the small WSL /tmp filesystem.
run_tmp=$(mktemp -d "$HOME/maestro-tmp.XXXXXXXX")
restore_stylus=
cleanup() {
  local status=$?
  trap - EXIT
  set +e
  if [[ -n $restore_stylus ]]; then
    if [[ $restore_stylus == null ]]; then
      device_shell settings delete secure stylus_handwriting_enabled >/dev/null
    else
      device_shell settings put secure stylus_handwriting_enabled "$restore_stylus" >/dev/null
    fi
    if [[ $(device_shell settings get secure stylus_handwriting_enabled) != "$restore_stylus" ]]; then
      echo "Warning: check stylus_handwriting_enabled on $device (was $restore_stylus)." >&2
      if (( status == 0 )); then status=2; fi
    fi
  fi
  rm -rf -- "${run_tmp:?}"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
export TMPDIR="$run_tmp"
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }\"-Djava.io.tmpdir=$run_tmp\""

# Suppress the handwriting tutorial during text entry, then restore the old value.
stylus=$(device_shell settings get secure stylus_handwriting_enabled) || die "Cannot read stylus setting."
case "$stylus" in
  0) ;;
  1|null)
    restore_stylus=$stylus
    device_shell settings put secure stylus_handwriting_enabled 0 >/dev/null
    [[ $(device_shell settings get secure stylus_handwriting_enabled) == 0 ]] || die "Cannot disable stylus handwriting."
    ;;
  *) die "Unexpected stylus setting: $stylus" ;;
esac

mkdir -p reports/local
output=$(mktemp -d "reports/local/$(date +%Y%m%d-%H%M%S)-XXXXXX")
report="$output/report.html"
printf 'Device ready. Output folder: %s/%s\n' "$PWD" "$output"

# tee keeps the output readable in WSL. pipefail propagates Maestro failures.
result=0
maestro --device "$device" test --format "$format" --output "$report" "${tag_args[@]}" "$@" 2>&1 |
  tee "$output/console.log" || result=$?

if [[ -s $report ]]; then
  printf 'HTML report: %s/%s\n' "$PWD" "$report"
else
  printf 'No HTML report generated. See %s/%s/console.log\n' "$PWD" "$output" >&2
  if (( result == 0 )); then result=2; fi
fi
exit "$result"
