#!/bin/bash
# Runs RemoteWake's logic against a simulated Mac: pmset, ioreg, pgrep, lsof and
# caffeinate are replaced by fakes, so no settings change and no password is needed.
#   ./tests/test.sh
cd "$(dirname "$0")/.."
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

pass=0; fail=0
check() { # check "description" expected actual
  if [ "$2" = "$3" ]; then pass=$((pass+1)); printf '  ok    %s\n' "$1"
  else fail=$((fail+1)); printf '  FAIL  %s (expected %s, got %s)\n' "$1" "$2" "$3"; fi
}

# --- A simulated Mac ---------------------------------------------------------
reset_mac() {
  SLEEP_DISABLED=0; BATT_LPM=0; AC_LPM=1; ON_BATTERY=1; BATTERY=75; UDP=1; LID=closed
  LIDAWAKE_STATE="LidAwake is off. Your Mac sleeps when the lid is closed."; LIDAWAKE_JOBS="Claude Code 1 · Done"
  rm -f "$TMP"/*.mark "$TMP/status" "$TMP/log" "$TMP/conf"
  # default settings, as in the service
  REACHABLE_ON_CHARGER=1; REACHABLE_ON_BATTERY=1; REACHABLE_MIN_BATTERY=30; LOW_POWER_WHEN_CLOSED=1
  GRACE=45; MIN_BATTERY=10; UDP_THRESHOLD=3
  awake=0; holder=""; last_seen=0
  write_lidawake
}
write_lidawake() { printf '%s\n0\n%s\nBattery %s%%\n%s\n' "$$" "$LIDAWAKE_STATE" "$BATTERY" "$LIDAWAKE_JOBS" > "$TMP/status"; }

pmset() {
  case "$*" in
    "-g ps") if [ "$ON_BATTERY" = 1 ]; then echo "Now drawing from 'Battery Power'"; else echo "Now drawing from 'AC Power'"; fi
             echo " -InternalBattery-0 (id=1)	$BATTERY%; discharging; present: true" ;;
    "-g")    echo "System-wide power settings:"; echo " SleepDisabled		$SLEEP_DISABLED" ;;
    "-g custom") printf 'Battery Power:\n lowpowermode         %s\nAC Power:\n lowpowermode         %s\n' "$BATT_LPM" "$AC_LPM" ;;
    "-a disablesleep 1") SLEEP_DISABLED=1 ;;
    "-a disablesleep 0") SLEEP_DISABLED=0 ;;
    "-b lowpowermode 1") BATT_LPM=1 ;;
    "-b lowpowermode 0") BATT_LPM=0 ;;
    *) echo "unexpected pmset $*" >&2 ;;
  esac
}
ioreg() { if [ "$LID" = closed ]; then echo '      "AppleClamshellState" = Yes'; else echo '      "AppleClamshellState" = No'; fi; }
pgrep() { echo 4242; }
lsof() { echo "COMMAND PID"; for _ in $(seq 1 "$UDP"); do echo "remoting 4242 UDP"; done; }
caffeinate() { :; }
date() { if [ "$1" = +%s ]; then echo "$NOW"; else command date "$@"; fi; }

export REMOTEWAKE_LIB=1 CONF="$TMP/conf" LOG="$TMP/log" LPM_MARK="$TMP/lpm.mark" OWN_MARK="$TMP/own.mark" LIDAWAKE_STATUS="$TMP/status"
# shellcheck source=../remotewake-daemon
source ./remotewake-daemon

run() { NOW=$1; tick; }   # one check of the service at time $1 (seconds)
no_idle() { REACHABLE_ON_CHARGER=0; REACHABLE_ON_BATTERY=0; }   # session-only mode

# --- Staying reachable -----------------------------------------------------------
echo "Lid closed on battery, 75%"
reset_mac; run 0
check "stays reachable (lid sleep off)" 1 "$SLEEP_DISABLED"
check "Low Power Mode on for battery" 1 "$BATT_LPM"

echo "Battery drops below the floor"
reset_mac; run 0; BATTERY=29; run 2
check "sleeps normally below 30%" 0 "$SLEEP_DISABLED"
ON_BATTERY=0; run 4
check "plugged in again: reachable again" 1 "$SLEEP_DISABLED"

echo "On the charger"
reset_mac; ON_BATTERY=0; BATTERY=5; run 0
check "reachable at any charge" 1 "$SLEEP_DISABLED"
REACHABLE_ON_CHARGER=0; run 2
check "charger option off: sleeps" 0 "$SLEEP_DISABLED"

echo "Lid opened"
reset_mac; run 0; LID=open; run 2
check "Low Power Mode back off with the lid open" 0 "$BATT_LPM"
check "still reachable" 1 "$SLEEP_DISABLED"

echo "Low Power Mode that was already on stays on"
reset_mac; BATT_LPM=1; run 0; LID=open; run 2
check "left on" 1 "$BATT_LPM"

# --- Remote sessions -------------------------------------------------------------
echo "Session-only mode: connect, then disconnect"
reset_mac; no_idle; LID=open; run 0
check "no session: lid sleep untouched" 0 "$SLEEP_DISABLED"
UDP=7; run 2
check "session: lid sleep off" 1 "$SLEEP_DISABLED"
check "session on battery: Low Power Mode on" 1 "$BATT_LPM"
UDP=1; run 10
check "within the grace period: still awake" 1 "$SLEEP_DISABLED"
run 50
check "after the grace period: sleeps" 0 "$SLEEP_DISABLED"
check "after the session: Low Power Mode back off" 0 "$BATT_LPM"

echo "Session below the floor but above 10%"
reset_mac; BATTERY=20; UDP=7; run 0
check "session still wakes it" 1 "$SLEEP_DISABLED"
UDP=1; run 60
check "after the session: sleeps (below floor)" 0 "$SLEEP_DISABLED"

echo "Very low battery"
reset_mac; BATTERY=5; UDP=7; run 0
check "below 10%: not held awake even for a session" 0 "$SLEEP_DISABLED"

echo "Lid sleep switched back on mid-session"
reset_mac; no_idle; UDP=7; run 0; SLEEP_DISABLED=0; run 2
check "switched off again so the session stays up" 1 "$SLEEP_DISABLED"

# --- LidAwake ----------------------------------------------------------------------
echo "LidAwake on, below the floor"
reset_mac; BATTERY=20; LIDAWAKE_STATE="LidAwake is on. Your Mac stays awake when the lid is closed."; SLEEP_DISABLED=1; write_lidawake
run 0
check "LidAwake's setting left alone" 1 "$SLEEP_DISABLED"

echo "LidAwake turned on during a session (session-only mode)"
reset_mac; no_idle; UDP=7; run 0
LIDAWAKE_STATE="LidAwake is on. Your Mac stays awake when the lid is closed."; write_lidawake
UDP=1; run 60
check "after disconnecting: still awake" 1 "$SLEEP_DISABLED"
LIDAWAKE_STATE="LidAwake is off. Your Mac sleeps when the lid is closed."; write_lidawake; run 62
check "LidAwake turned off later: sleeps" 0 "$SLEEP_DISABLED"

echo "LidAwake armed while an agent job runs (session-only mode)"
reset_mac; no_idle; LIDAWAKE_STATE="LidAwake is armed"; LIDAWAKE_JOBS="Claude Code 1 · Running"; write_lidawake
UDP=7; run 0; UDP=1; run 60
check "job running: still awake" 1 "$SLEEP_DISABLED"
LIDAWAKE_JOBS="Claude Code 1 · Done"; write_lidawake; run 62
check "job finished: sleeps" 0 "$SLEEP_DISABLED"

echo "LidAwake not running"
reset_mac; no_idle; LIDAWAKE_STATE="LidAwake is on."; write_lidawake
sed -i '' "1s/.*/999999/" "$TMP/status"    # a process that doesn't exist
UDP=7; run 0; UDP=1; run 60
check "stale LidAwake status ignored: sleeps" 0 "$SLEEP_DISABLED"

echo "Someone else's lid-sleep setting"
reset_mac; no_idle; SLEEP_DISABLED=1
UDP=7; run 0; UDP=1; run 60
check "not switched off by RemoteWake: left alone" 1 "$SLEEP_DISABLED"

# --- Settings file -------------------------------------------------------------------
echo "Settings file"
reset_mac
printf 'REACHABLE_MIN_BATTERY = 80\nREACHABLE_ON_CHARGER=0\nPOLL=$(touch %s/pwned)\nNOT_A_SETTING=5\n' "$TMP" > "$TMP/conf"
load_settings
check "a setting is read" 80 "$REACHABLE_MIN_BATTERY"
check "a second setting is read" 0 "$REACHABLE_ON_CHARGER"
check "anything that isn't a number is ignored" no "$([ -e "$TMP/pwned" ] && echo yes || echo no)"
check "unknown names are ignored" "" "${NOT_A_SETTING:-}"
run 0
check "75% is below the 80% floor: sleeps" 0 "$SLEEP_DISABLED"

echo
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
