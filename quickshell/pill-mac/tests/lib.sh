# Sourced by every test that talks to Hammerspoon. A bare hs call reads the
# keyboard and can wait forever, so this one closes stdin and stops by itself.
# hs sometimes aborts (134) while starting, before it sends anything. Try again.
hs() {
    hs_once "$@" && return 0 || code=$?
    [ "$code" = 134 ] || return "$code"
    hs_once "$@"
}
hs_once() {
    perl -e 'alarm shift; exec @ARGV or exit 127' "${HS_LIMIT:-25}" hs -t 15 "$@" </dev/null
}
# Every live test calls this first: live <seconds it may take>. It waits until
# nobody has used the mouse or keyboard for ten seconds, says in the Pill that a
# test is coming, and stops the test when someone comes back (75) or when it runs
# too long (124). PILL_NOW=1 skips only the wait.
live() {
    if [ -z "${PILL_NOW:-}" ]; then
        since=$(date +%s); told=
        while :; do
            # Behind the lock screen a click reaches nothing, so a locked Mac counts as in use.
            idle=$(hs -c 'print((hs.caffeinate.sessionProperties() or {}).CGSSessionScreenIsLocked and 0 or math.floor(hs.host.idleTime()))' | tail -1)
            case "$idle" in ''|*[!0-9]*) echo "FAIL: Hammerspoon does not answer" >&2; exit 1;; esac
            [ "$idle" -lt "${PILL_QUIET:-10}" ] || break
            [ -n "$told" ] || echo "Waiting for the mouse and keyboard to rest" >&2
            told=1
            [ $(($(date +%s) - since)) -lt "${PILL_WAIT:-300}" ] || { echo "SKIP: this Mac is in use" >&2; exit 75; }
            sleep 2
        done
    fi
    trap 'ending; echo "FAIL: stopped after its time limit" >&2; exit 124' TERM
    trap 'ending; echo "STOPPED: someone is using this Mac ($(cat "$PILL_FLAG" 2>/dev/null))" >&2; exit 75' USR1
    # A test started by this one does not wait, tell or watch again.
    if [ -n "${PILL_FLAG:-}" ]; then live_limit "$1" ''; return; fi
    PILL_NOW=1; PILL_FLAG=$(mktemp "${TMPDIR:-/tmp}/pill-live.XXXXXX"); export PILL_NOW PILL_FLAG
    live_limit "$1" "$PILL_FLAG"
    case "$(hs -c "dofile([[$(cd "$(dirname "$0")" && pwd)/live.lua]])(hs,[[$PILL_FLAG]])")" in
        *watching*) ;;
        *) echo "FAIL: cannot see the mouse and keyboard, so nothing would stop this test" >&2; exit 1;;
    esac
    minutes=$((($1 + 59) / 60)); [ "$minutes" = 1 ] && minutes="1 minute" || minutes="$minutes minutes"
    # A card shows one line of each and cuts the rest.
    hs -c "pill.overlay.alert({key='live-test',app='Pill',title='Test about to run, up to $minutes',text='Move the mouse or press a key to stop it.'})" >/dev/null
    sleep "${PILL_NOTICE:-4}"
    hs -c "pill.overlay.view:evaluateJavaScript([[for(const n of alerts.children)if(n.dataset.key==='live-test')retire(n)]])" >/dev/null
    sleep .5
}
# First thing in every EXIT trap of a live test: from here on nothing cuts it short,
# so everything is put back even if the person returns during the restore.
ending() { trap '' TERM USR1; }
# Polls, so it ends with the test. Its output is closed so pipes end too. The shell
# acts on a signal only when its command ends, so everything it started is stopped
# as well, parents first.
live_limit() {
    perl -e '($p,$n,$flag)=@ARGV; sub seen { $flag ne "" && -s $flag }
        for(1..$n*5){last if seen(); select undef,undef,undef,.2; kill 0,$p or last}
        if(kill 0,$p){
            $how=seen() ? "USR1" : "TERM"; @all=($p);
            for($i=0;$i<@all;$i++){push @all,grep {$_!=$$} split /\s+/,`pgrep -P $all[$i]`}
            kill $how,@all;
            select undef,undef,undef,.2 while $flag ne "" && kill 0,$p;
        }
        unlink $flag if $flag ne ""' $$ "$1" "$2" >/dev/null 2>&1 </dev/null &
}
