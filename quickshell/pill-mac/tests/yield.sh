#!/bin/sh
# A live test gives way to the person at the Mac. Runs lib.sh and live.lua with a
# pretend hs: no pointer, no keys, no Pill. usage: LUA=lua5.4 sh tests/yield.sh
set -eu
cd "$(dirname "$0")"
unset PILL_FLAG PILL_NOW
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
export WORK="$work" LUA="${LUA:-lua}" PILL_NOTICE=0
cp lib.sh "$work/"; cp live.lua "$work/"
mkdir "$work/bin"
# hs -c <code> runs live.lua for real and writes everything else down. "event"
# sends one event to the tap: process that made it, kind, how far it moved.
cat > "$work/pretend.lua" <<'LUA'
local work=os.getenv("WORK")
local function append(name,text) local f=io.open(work.."/"..name,"a");f:write(text,"\n");f:close() end
local seen
pill={overlay={alert=function(a) append("cards",a.title.." | "..a.text) end,view={evaluateJavaScript=function() end}}}
local kinds={mouseMoved=5,keyDown=10,leftMouseDown=1,rightMouseDown=3,otherMouseDown=25,leftMouseDragged=6,rightMouseDragged=7,scrollWheel=22}
hs={processInfo={processID=500},settings={get=function() end},
    eventtap={event={types=setmetatable(kinds,{__index=function(_,k) error("unknown kind "..k) end}),
        properties={eventSourceUnixProcessID="pid",mouseEventDeltaX="dx",mouseEventDeltaY="dy"}},
        new=function(_,fn) seen=fn;return {start=function(s) return s end,stop=function() end,isEnabled=function() return true end} end}}
if arg[1]=="event" then
    local f=io.open(work.."/armed");if not f then return end
    local code=f:read("a");f:close();print=function() end;pill.overlay.alert=function() end;load(code)()
    local e={pid=tonumber(arg[2]),dx=tonumber(arg[4]),dy=0}
    local passed=seen({getProperty=function(_,k) return e[k] end,getType=function() return kinds[arg[3]] end})
    assert(passed==false,"the event must still reach its app")
else
    local code=arg[#arg]
    if code:find("live.lua",1,true) then local f=io.open(work.."/armed","w");f:write(code);f:close();load(code)()
    elseif code:find("pill.overlay",1,true)==1 then load(code)()
    elseif code:find("idleTime",1,true) then print(99)
    else append("did",code) end
end
LUA
printf '#!/bin/sh\nexec "$LUA" "$WORK/pretend.lua" "$@"\n' > "$work/bin/hs"; chmod +x "$work/bin/hs"
PATH="$work/bin:$PATH"
cat > "$work/test.sh" <<'EOT'
set -eu
. "$(dirname "$0")/lib.sh"
live 60
restore() { ending; hs -c "restore one"; sleep "${SLOW:-0}"; hs -c "restore two"; }
trap restore EXIT
hs -c begin
got=$(sleep "$REST"; echo done)
hs -c "after $got"
EOT
sed 's/^live 60/live 2/' "$work/test.sh" > "$work/short.sh"
cat > "$work/outer.sh" <<'EOT'
set -eu
. "$(dirname "$0")/lib.sh"
live 60
trap 'ending; ending; hs -c "outer restore"' EXIT
sh "$(dirname "$0")/test.sh"
hs -c "outer after"
EOT
event() { "$LUA" "$work/pretend.lua" event "$@"; }
did() { cat "$work/did" 2>/dev/null | tr "\n" ,; }
begin() { rm -f "$work/did" "$work/armed" "$work/cards"; started=$(date +%s); sh "$work/$1.sh" 2> "$work/said" & run=$!; }
until_did() { for i in $(seq 1 50); do case "$(did)" in *"$1"*) return;; esac; sleep .1; done; echo "FAIL: never did $1: $(did)"; cat "$work/said"; exit 1; }
ends() { # name, exit code, what was done
    code=0; wait $run || code=$?
    if [ "$code" != "$2" ] || [ "$(did)" != "$3" ] || [ $(($(date +%s) - started)) -gt 8 ]; then
        echo "FAIL $1: exit $code after $(($(date +%s) - started)) s, did $(did)"; cat "$work/said"; exit 1
    fi
    echo "ok $1"
}
export REST=10
begin test; until_did begin; event 0 mouseMoved 4; ends "moving the mouse stops it" 75 "begin,restore one,restore two,"
grep -q "mouseMoved" "$work/said"
begin test; until_did begin; event 0 keyDown 0; ends "typing stops it" 75 "begin,restore one,restore two,"
begin outer; until_did begin; event 0 leftMouseDown 0; ends "a test inside a test restores both" 75 "begin,restore one,restore two,outer restore,"
begin short; ends "the time limit restores too" 124 "begin,restore one,restore two,"
export REST=2
begin test; until_did begin; event 500 mouseMoved 90; event 500 keyDown 0; event 500 leftMouseDown 0; event 0 mouseMoved 0
ends "its own events do not stop it" 0 "begin,after done,restore one,restore two,"
[ "$(cat "$work/cards")" = "Test about to run, up to 1 minute | Move the mouse or press a key to stop it." ] || { echo "FAIL notice: $(cat "$work/cards")"; exit 1; }
export REST=0 SLOW=2
begin test; until_did "restore one"; event 0 mouseMoved 4; ends "coming back during the restore does not cut it" 0 "begin,after done,restore one,restore two,"
export PILL_NOTICE=10
begin test; for i in $(seq 1 50); do [ -s "$work/cards" ] && break; sleep .1; done
event 0 mouseMoved 4; ends "moving during the notice means it never starts" 75 ""
echo "PASS live tests give way"
