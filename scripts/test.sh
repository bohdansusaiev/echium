#!/bin/zsh
# Everything `swift test` runs, in processes side by side: under half a minute after the build.
#   ./scripts/test.sh              all tests, as often as CI runs them
#   ./scripts/test.sh --changed    only what the files changed since main can break, without the slowest window tests:
#                                  for while you work. It says what it leaves out
#   ./scripts/test.sh --changed HEAD   the same, for what isn't committed yet (or since any commit)
#   ./scripts/test.sh --fuzz 200   all tests, then the pages' fuzz test 200 rounds
#   … --scratch-path ../build      with a build folder of its own, as `swift build` takes it
# Each process gets a home and settings of its own: a home alone doesn't part their settings, which macOS otherwise keeps
# in one process for all, so tests read what others had just written. That made them fail now and then.
set -u
unsetopt bg_nice   # zsh puts what it starts with & behind everything else on the Mac
zmodload zsh/datetime
cd "${0:a:h:h}"
BUILD=() CHANGED="" SINCE="" ROUNDS=""
while (( $# )); do
    case $1 in
        --changed) CHANGED=yes; [[ -n ${2:-} && $2 != -* ]] && { SINCE=$2; shift } ;;
        --fuzz) ROUNDS=200; [[ ${2:-} == <-> ]] && { ROUNDS=$2; shift } ;;
        --scratch-path) BUILD=(--scratch-path "${2:?--scratch-path needs a folder}"); shift ;;
        *) print -u2 "unknown option $1"; exit 2 ;;
    esac
    shift
done
[[ -n $CHANGED && -n $ROUNDS ]] && { print -u2 "--changed or --fuzz, not both"; exit 2 }

# MARK: What to run

KIT=yes PLAYER=yes APP=yes WINDOWS=yes SLOW=""   # SLOW: the window tests to leave out
# Half of the window tests' time, on every page whatever changed.
SLOWEST='(fuzzPages|noPageIsShorterWithAScrollBar|aBigLibraryOpensLikeASmallOne)'
if [[ -n $CHANGED ]]; then
    # Committed or not, and new files too. A file that moved counts at both its places.
    main=""
    for name in ${=SINCE:-main echium/main origin/main}; do
        [[ -z $main ]] && main=$(git rev-parse -q --verify "$name^{commit}")
    done
    if base=$(git merge-base HEAD "$main" 2>/dev/null) && changed=$(git diff --name-only --no-renames "$base") &&
        new=$(git ls-files --others --exclude-standard); then
        files=(${(f)changed} ${(f)new})
        print "Changed since ${SINCE:-main} (${base[1,7]}): $#files files"
    else
        print "No ${SINCE:-main} to compare with: everything runs."; CHANGED=""
    fi
fi
if [[ -n $CHANGED ]]; then
    KIT="" PLAYER="" APP="" WINDOWS="" SLOW=$SLOWEST
    for file in $files; do
        case $file in
            # Nothing in the tests reads these.
            *.md|docs/*|Assets/*|Packaging/*|.github/*|LICENSE|.gitignore|.swiftlint.yml|scripts/*) ;;
            # No test has them: that they compile is all there is to know. The packaged app's have scripts/e2e.sh.
            Sources/EchiumMain/*|Sources/EchiumWidgets/*|Sources/EchiumUpdater/*|Tests/EchiumE2ETests/*) ;;
            Sources/Echium/Views/*) APP=yes WINDOWS=yes ;;   # the player knows no view
            Sources/Echium/*|Sources/WidgetShared/*|Sources/UpdaterKit/*) PLAYER=yes APP=yes WINDOWS=yes ;;
            Tests/YTMKitTests/*.swift) KIT=yes ;;
            Tests/EchiumTests/*) PLAYER=yes APP=yes ;;
            Tests/EchiumUITests/PageFuzzTests.swift|Tests/EchiumUITests/CostTests.swift|\
            Tests/EchiumUITests/TestWindow.swift) WINDOWS=yes SLOW="" ;;
            Tests/EchiumUITests/*) WINDOWS=yes ;;
            # YTMKit, which all of it is built on, the tests' own support and recorded answers, Package.swift, and
            # whatever isn't in this list yet.
            *) print "$file can change anything: everything runs."; KIT=yes PLAYER=yes APP=yes WINDOWS=yes SLOW=""; break ;;
        esac
    done
    [[ -z $KIT ]] && print "– skipped: YTMKitTests, nothing they use has changed"
    if [[ -z $APP ]]; then print "– skipped: EchiumTests, nothing they use has changed"
    elif [[ -z $PLAYER ]]; then print "– skipped: the player's tests, only views have changed"; fi
    if [[ -z $WINDOWS ]]; then print "– skipped: EchiumUITests, nothing they use has changed"
    elif [[ -n $SLOW ]]; then print "– skipped: the slowest window tests, ${${SLOW//[()]/}//|/, }. Run them all before a PR"; fi
fi

# MARK: Running it

swift build --build-tests $BUILD || exit 1
[[ -z $KIT$PLAYER$APP$WINDOWS ]] && { print "✔ It builds, and no test covers what changed."; exit 0 }
START=$EPOCHREALTIME
LOGS=$(mktemp -d); trap 'rm -rf "$LOGS"' EXIT

# `swift test` takes a second or more to find the tests and start them, and each process would wait for that. So they are
# started as it does, where they're found as this Xcode has them; otherwise by `swift test` itself.
HELPER="${$(xcrun --find swift):h:h}/libexec/swift/pm/swiftpm-testing-helper"
PRODUCTS=$(swift build --show-bin-path $BUILD)
DEVELOPER="$(xcode-select -p)/Platforms/MacOSX.platform/Developer"
run() {   # test target, tests to run, tests to leave out
    local tests="$PRODUCTS/$1.xctest/Contents/MacOS/$1" which=(--filter "^$1\\.$2")
    [[ -n $3 ]] && which+=(--skip "$3")
    if [[ -x $HELPER && -x $tests ]]; then
        DYLD_FRAMEWORK_PATH="$DEVELOPER/Library/Frameworks:$DEVELOPER/Library/PrivateFrameworks" \
            DYLD_LIBRARY_PATH="$DEVELOPER/usr/lib" \
            "$HELPER" --test-bundle-path "$tests" $which "$tests" --testing-library swift-testing
    else
        swift test --skip-build --ignore-lock $BUILD $which
    fi
}
part() {   # name, test target, tests to run, tests to leave out
    local home="$LOGS/$1-home" log="$LOGS/$1.log" start=$EPOCHREALTIME
    mkdir -p "$home/Library/Preferences" "$home/tmp"
    export __CFPREFERENCES_AVOID_DAEMON=1 CFFIXED_USER_HOME="$home" TMPDIR="$home/tmp/"
    run "$2" "$3" "$4" > "$log" 2>&1
    local status_=$?
    # A filter that no longer matches anything passes, having run nothing.
    grep -qE "Test run with [1-9]" "$log" || status_=1
    if (( status_ )); then
        touch "$LOGS/failed"
        print "✘ $1"; grep -A2 -E "✘|error:|SEED" "$log" || tail -20 "$log"
    elif [[ $1 != windows* ]]; then
        printf "✔ $1: %s (%.0f s)\n" "$(grep -oE '[0-9]+ tests? in' "$log" | tail -1 | grep -oE '^[0-9]+ tests?')" \
            $((EPOCHREALTIME - start))
    fi
}
# The window tests, in processes that share them: each test is run by the first one free (Tests/TestSupport/Shared.swift),
# so a new test needs no list to be in. Half their time is waiting, hence eight on any Mac with the memory.
CORES=$(sysctl -n hw.ncpu) SHARERS=$(( CORES < 8 ? CORES : 8 ))
windows() {   # tests to run, tests to leave out
    # They wait for the app however long it takes, so the player's tests, which go by the clock, go first.
    setopt local_options bg_nice
    local start=$EPOCHREALTIME share=$(mktemp -d "$LOGS/share.XXXX") n
    for n in {1..$SHARERS}; do ECHIUM_SHARE=$share part "windows $n" EchiumUITests "$1" "$2" & done
    wait
    # Each leaves a word in its test's file at the end, passed or failed.
    local taken=($share/*(N)) run=($share/*(NL+0))
    if (( ! $#run || $#run < $#taken )); then
        touch "$LOGS/failed"; print "✘ windows: $#run of $#taken tests ran to their end"
    elif [[ ! -e $LOGS/failed ]]; then
        printf "✔ windows: %d cases (%.0f s)\n" $#run $((EPOCHREALTIME - start))
    fi
}

[[ -n $WINDOWS ]] && windows "" "$SLOW" &
# The player's first, before the others that use every core. All of these are done before the window tests are.
[[ -n $PLAYER ]] && part player EchiumTests Player ""
[[ -n $APP ]] && part app EchiumTests "" '^EchiumTests\.Player' &
[[ -n $KIT ]] && part YTMKit YTMKitTests "" "" &
wait
[[ -n $ROUNDS ]] && ECHIUM_FUZZ_ROUNDS=$ROUNDS windows '.*fuzzPages' ""
printf "%.0f s after the build\n" $((EPOCHREALTIME - START))
[[ ! -e "$LOGS/failed" ]]
