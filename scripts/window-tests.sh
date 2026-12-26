#!/bin/zsh
# CI's window tests, which say where they got stuck: past the limit, the test that was running and what each thread of it
# was doing, then they're stopped. `swift test` alone holds its lines back until it ends, so a stuck run said nothing.
#   ./scripts/window-tests.sh [seconds]      … more arguments go to swift test
set -u
LIMIT=${1:-720}; (( $# )) && shift
LOG=$(mktemp); trap 'rm -f "$LOG"' EXIT
# A terminal of its own, so that each line comes as it's written.
script -q -F "$LOG" swift test --filter FonolaUITests "$@" < /dev/null &
RUN=$!
below() { local child; for child in $(pgrep -P $1); do print $child; below $child; done }
for (( waited = 0; waited < LIMIT; waited += 2 )); do
    kill -0 $RUN 2>/dev/null || { wait $RUN; exit $? }
    sleep 2
done
print "\n✘ Stuck: still running after $LIMIT seconds. Started and not ended:"
python3 - "$LOG" <<'P'
import re, sys
text = re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", open(sys.argv[1], errors="replace").read())
open_ = {}
for line in re.split(r"[\r\n]+", text):
    if m := re.search(r"Test (?:case passing .* to )?(\w+\([^)]*\)).* started", line): open_[m[1]] = line.strip()
    elif m := re.search(r"Test (\w+\([^)]*\)).* (passed|failed) after", line): open_.pop(m[1], None)
print("\n".join(open_.values()) or "none")
P
TREE=($(below $RUN))
for pid in $TREE; do
    [[ $(ps -o command= -p $pid) == *(xctest|swiftpm-testing-helper)* ]] && sample $pid 3 -mayDie 2>/dev/null | head -400
done
kill -9 $TREE $RUN 2>/dev/null
exit 1
