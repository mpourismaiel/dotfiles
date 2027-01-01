-- The suggestion card, the answers and the changes by time of day, with a pretend clock and
-- screen. Focus and the theme and bar rules are the real ones. Plain Lua.
local clock=os.time({year=2026,month=12,day=28,hour=11})
local date,time=os.date,os.time
os.date=function(f,t) return date(f,t or clock) end
os.time=function(t) return t and time(t) or clock end
local store,cards,drops,asked,input,found,code,runs={},{},0,nil,nil,{},0,0
local private,waiting,here,onScreen,drawn=false,false,true,false,true
-- Settings are saved as copies, as on the Mac.
local function copy(v) if type(v)~="table" then return v end local t={} for k,x in pairs(v) do t[k]=copy(x) end return t end
local hs={settings={get=function(k) return copy(store[k]) end,set=function(k,v) store[k]=copy(v) end},
  json={encode=function(v) return v end,decode=function() return copy(found) end},
  task={new=function(_,cb) local t={};function t:setInput(v) input=v end;function t:start() runs=runs+1;cb(code,"x");return true end;function t:isRunning() return false end;return t end},
  timer={doAfter=function() end}}
local focus=dofile("hammerspoon/focus.lua")(hs)
local rules=dofile("hammerspoon/bars.lua")
local bars={capsules={open=true},island={open=true},line={open=true},ink={open=true}}
local picked,palette
local function fresh() picked,palette=rules(bars,{ink="ink"},{look="orbit",open="capsules",closed="island"}),"sky" end
fresh()
local suggest
local function start(record)
  onScreen=false
  suggest=dofile("hammerspoon/suggest.lua")(hs,{script="x.py",record=record~=false,
    state=function() return {tiles={{"Updates","toolOpen","Updates"}}} end,
    now=function() return {look=picked.look,theme=palette,open=picked.open,closed=picked.closed,before=picked.before} end,
    put=function(t) picked.put(t);if t.look then palette=t.theme end end,
    act=function(a,v) if picked.act(a,v) and a=="look" then palette="own" end end,
    draw=function(s) asked=s;if drawn then suggest.drawn({id=s.id,html="<i>"..s.id.."</i>"}) end end,
    show=function(card) cards[#cards+1]=card;onScreen=true;suggest.shown() end,
    drop=function() drops=drops+1;onScreen=false end,changed=function() end,
    blocked=function() return private or waiting end,allowed=function(item) return focus.allowed(item,nil,nil) end,
    visible=function() return onScreen end,here=function() return here end})
end
local function at(d,h) clock=time({year=2026,month=12,day=d,hour=h}) end
local function quiet(why) local n=#cards;suggest.tick();suggest.tick();assert(#cards==n,why) end
local function card(id,why) local n=#cards;suggest.tick();assert(#cards==n+1 and cards[#cards].mock=="<i>"..id.."</i>",why) end
local function bar() return picked.look.." "..palette.." "..picked.open.." "..picked.closed end
local function is(want,why) assert(bar()==want,why..": "..bar()) end
local function s(id,more) local t={id=id,kind=id:match("^%w+"),title="T "..id,why="because"} for k,v in pairs(more or {}) do t[k]=v end return t end

found={s("tools:Updates",{name="Updates",before="Calendar"}),s("dock:tray",{name="tray",before="inbox"}),s("view:done:Week",{page="done",value="Week"})}
-- Off unless the usage record is on.
start(false);quiet("no record")
assert(runs==0 and suggest.page().record==false and not suggest.page().on and not suggest.page().next)
start();at(28,8);quiet("not before 09:00");assert(runs==0)
at(28,11)
-- Nobody sees it in any of these, so it waits.
here=false;quiet("nobody there, locked or in a call");assert(runs==1,"the search does not wait")
assert(#input.changes==0 and #input.gone==0 and input.tiles,"the finder gets what the Pill has now")
here=true;private=true;quiet("private mode")
assert(not suggest.page(true).next,"nothing on the page in private mode either")
private=false;waiting=true;quiet("recording, asleep or in a meeting");waiting=false
for _,kind in ipairs({"quiet","meetings","workspace"}) do focus.set({kind=kind,minutes=0});quiet("Focus: "..kind) end
focus.set({kind="off"});onScreen=true;quiet("another card is there");onScreen=false
drawn=false;quiet("the page has not drawn it");assert(not store["pill.suggestCard"],"nothing shown, nothing marked")
suggest.drawn({id="other",html="x"});suggest.tick();suggest.drawn({id=asked.id,html=""})
suggest.tick();private=true;suggest.drawn({id=asked.id,html="x"});private=false
assert(#cards==0,"a late, empty or wrong picture shows nothing")
drawn=true
card("tools:Updates","shown once someone is there")
local c=cards[#cards]
assert(c.id=="suggest" and c.keep and c.app=="Pill" and c.button=="Try it" and c.no=="No" and c.text=="because" and not c.stay,"it stays, and asks")
quiet("one at a time");assert(suggest.up() and #suggest.page().changes==0,"nothing changes before an answer")

-- Private mode and Focus take it down. It comes back the same day, once.
private=true;onScreen=false;quiet("hidden");private=false;card("tools:Updates","back after private mode");quiet("once")
onScreen=false;card("tools:Updates","back after the Inbox closed it")
-- A reload the same day stays silent. The next day it asks again.
start();quiet("not twice on one day");at(29,3);start();quiet("03:00 is still that day")
at(29,10);card("tools:Updates","the next day")
-- A click on the card only looks at the list.
onScreen=false;suggest.opened();quiet("not again that day");assert(suggest.page().next.id=="tools:Updates","it waits on the page")
-- An answer for something else, or a stale one, does nothing.
assert(not suggest.act("try","dock:tray") and not suggest.act("no","nothing") and #suggest.page().changes==0)

-- Try it. One suggestion a day, so the next waits for tomorrow.
assert(suggest.act("try","tools:Updates").title=="T tools:Updates")
assert(suggest.page().changes[1].name=="Updates" and not suggest.page().next);quiet("one a day")
start();quiet("also after a reload");assert(#suggest.page().changes==1,"saved")
-- No: it never returns.
at(30,10);card("dock:tray","the next one");local was=drops;suggest.act("no");assert(drops==was+1 and not onScreen)
assert(#suggest.page().changes==1 and store["pill.suggestGone"][1]=="dock:tray")
at(31,10);card("view:done:Week","refused, so the third one");assert(#input.changes==1 and input.gone[1]=="dock:tray","the finder hears both")
-- Undo: back as it was, and it never returns either.
suggest.act("undo","tools:Updates");assert(#suggest.page().changes==0 and store["pill.suggestGone"][2]=="tools:Updates")
suggest.act("undo","tools:Updates");assert(#store["pill.suggestGone"]==2,"twice is once")
-- Off takes the card down and keeps what was accepted.
store["pill.suggestMade"]={s("tools:Kept",{name="Kept"})}
suggest.act("off");assert(not onScreen and not suggest.up() and not suggest.page().on and not suggest.page().next and #suggest.page().changes==1)
local n=runs;at(31,12);store["pill.suggestFound"]=nil;quiet("off");assert(runs==n,"no search either")
suggest.act("on");assert(suggest.page().on)
-- A failed search suggests nothing and waits for the next day.
code=1;suggest.tick();assert(runs==n+1 and not suggest.page().next);quiet("failed");assert(runs==n+1);code=0
suggest.act("gone");suggest.act("undo");suggest.act(nil)

-- A theme and a bar for a part of the day.
local function days() store={};fresh();start();store["pill.suggestFound"]={day="2026-12-28",list={}};store["pill.suggestCard"]={day="2026-12-28",answered="2026-12-28"} end
local function made(...) store["pill.suggestMade"]={...} end
local night=s("look:evening:ink",{part="evening",value="ink"})
at(28,15);days();made(night);suggest.time();is("orbit sky capsules island","not before 18:00")
at(28,18);suggest.time();is("ink own ink ink","at 18:00, with the bars of that theme")
at(29,5);suggest.time();is("ink own ink ink","until 06:00")
start();suggest.time();is("ink own ink ink","a reload changes nothing")
at(29,6);suggest.time();is("orbit sky capsules island","and back, with the old palette and bars")
at(29,7);suggest.time();is("orbit sky capsules island","only once")
-- What you pick by hand wins, that evening and after it.
at(29,18);suggest.time();picked.act("look","watch");palette="own";suggest.time();is("watch own capsules island","your choice stays")
at(30,6);suggest.time();is("watch own capsules island","nothing to take back")
at(30,18);suggest.time();is("ink own ink ink","the next evening it comes again")
picked.act("closedBar","line");at(31,7);suggest.time();is("watch own capsules line","a bar changed by hand stays, the rest goes back")
-- Try it during its part applies at once. Undo takes it back at once.
at(28,20);days();store["pill.suggestCard"]=nil;store["pill.suggestFound"].list={night}
suggest.act("try",night.id);is("ink own ink ink","at once")
suggest.act("undo",night.id);is("orbit sky capsules island","undone at once")
-- From one part straight to another.
at(28,20);days();made(night,s("look:morning:watch",{part="morning",value="watch"}))
suggest.time();at(29,6);suggest.time();is("watch own capsules island","evening to morning")
at(29,12);suggest.time();is("orbit sky capsules island","and back to the first one")
-- A bar alone, a bar with a theme, and names that are gone.
at(28,20);days();made(s("bar:evening:line",{part="evening",value="line"}));suggest.time();is("orbit sky line line","a bar")
at(29,6);suggest.time();is("orbit sky capsules island","a bar back")
at(28,20);days();made(night,s("bar:evening:line",{part="evening",value="line"}));suggest.time();is("ink own line line","a theme with another bar")
at(29,6);suggest.time();is("orbit sky capsules island","both back")
at(28,20);days();made(s("bar:evening:gone",{part="evening",value="gone"}));suggest.time();is("orbit sky capsules island","a bar that is gone")
-- Already on it: nothing to do, and nothing to take back.
at(28,20);days();picked.act("look","ink");palette="own";made(night);suggest.time();at(29,6);suggest.time();is("ink own ink ink","it was yours")
print("PASS suggestions: asks when you are there, once a day, Try it, No, Undo, off, and by time of day")
