#!/bin/sh
# Is the Pill really on screen? Its page can answer while the window is gone or
# draws nothing. Only looks: no pointer, no page change, so it need not wait for
# a free Mac. Tries for 20 seconds, because the Pill takes a moment to come back.
set -eu
. "$(dirname "$0")/lib.sh"
cd "$(dirname "$0")/.."
# Prints: <window number> <drawn, blank, unknown or locked>
look() {
    hs -c "local w=pill.view:hswindow(); local id=w and w:id()
        local blank=dofile([[$PWD/hammerspoon/visible.lua]])(hs).blank(id)
        local locked=(hs.caffeinate.sessionProperties() or {}).CGSSessionScreenIsLocked
        print(id or 0, locked and 'locked' or blank and 'blank' or blank==false and 'drawn' or 'unknown')" | tail -1
}
# macOS lists what is on screen, so this does not take Hammerspoon's word for it.
listed() {
    osascript -l JavaScript -e 'ObjC.import("CoreGraphics")
        function run(argv) {
            const all=ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly,0)))
            const w=all.find(w=>w.kCGWindowNumber===Number(argv[0])&&w.kCGWindowAlpha>0), b=w&&w.kCGWindowBounds
            return b ? `${b.Width}x${b.Height} at ${b.X},${b.Y}` : ""
        }' "$1"
}
end=$(($(date +%s) + ${SEEN_WAIT:-20}))
while :; do
    set -- $(look)
    case "${1:-}" in
        ''|*[!0-9]*) why="Hammerspoon or the Pill does not answer";;
        *)  where=$(listed "$1")
            if [ "$2" = locked ]; then why="this Mac is locked, so nobody can tell. Unlock it and run this again"
            elif [ -z "$where" ]; then why="the Pill's window is missing from the screen"
            elif [ "$2" = blank ]; then why="the Pill's window is on screen but blank"
            elif [ "$2" != drawn ]; then why="macOS gave no picture of the Pill's window"
            else echo "PASS the Pill is on screen and drawn: $where"; exit 0; fi;;
    esac
    [ "$(date +%s)" -lt "$end" ] || { echo "FAIL: $why" >&2; exit 1; }
    sleep 2
done
