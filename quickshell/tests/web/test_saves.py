#!/usr/bin/env python3
"""What is made on the pages stays: tasks, meetings and memos in the real pill, without a pause between edits.

Each step looks at the page and at web.json. The pages are driven from inside, so the next
edit comes as soon as the page is there, faster than a person can be."""
import glob
from shell import *
fi = FakeInput(); fi.move(300, 900); other = desk("--plain")
def quit(p): os.killpg(p.pid, signal.SIGTERM); wait(lambda: not procs("qs -p") and not procs("probe.py"), 8)
def up(**env): p = background("qs.log", "sh", PILL + "/run-pill.sh", "--web", env={**os.environ, **env}); check("the web pill is up", wait(lambda: state().get("ready"), 30)); time.sleep(2); return p
kept = lambda: json.load(open(web)); shown = lambda: js("entries"); titles = lambda rows: [e["title"] for e in rows]
def same(name, want, t=4):
    """The page and the file hold exactly these titles, and agree on everything else."""
    ok = wait(lambda: titles(shown()) == want and kept()["entries"] == shown(), t); check(name, ok, "" if ok else {"want": want, "page": titles(shown()), "file": titles(kept()["entries"])})
def drive(code, t=20):
    """Run a script in the page that may wait for the page itself. Says what it returned."""
    js("window.__r=undefined;(async()=>{const until=async f=>{for(let i=0;i<900;i++){const v=f();if(v)return v;await new Promise(r=>setTimeout(r,4))}throw Error('waited too long: '+f)};"
       "const to=async p=>{send('open',p);await until(()=>data.page===p)},form=()=>root.querySelector('form'),row=(a,t)=>[...root.querySelectorAll('button[data-action='+a+']')].find(b=>entries[b.dataset.value]?.title===t);"
       "const add=(title,more={})=>{const f=form().elements;f.title.value=title;for(const k in more)f[k].value=more[k];form().requestSubmit()};" + code + "})().then(v=>window.__r={ok:v??true},e=>window.__r={error:String(e)});0")
    r = wait(lambda: js("window.__r"), t) or {"error": "no answer"}
    if "error" in r: check("the script on the page ran", False, r)
    return r.get("ok")

# ---- a home where something was saved before ----
p = start("--web"); wait(lambda: state().get("ready"), 30); time.sleep(3); quit(p)
settings = glob.glob(HOME + "/.local/state/**/launcher.json", recursive=True)[0]; web = os.path.dirname(settings) + "/web.json"; TODAY = time.strftime("%Y-%m-%d")
liked = json.load(open(settings)); liked.update(favorites=["b", "a"], pinned=["c"]); json.dump(liked, open(settings, "w"))
put(web, json.dumps({"entries": [{"kind": "task", "title": "before", "date": TODAY}, {"kind": "meeting", "title": "old meeting", "date": TODAY, "time": "09:00", "endTime": "09:30"}], "journal": {"memos": ["old memo"]}, "prefs": {}}))
p = up(); want = ["before", "old meeting"]; same("what was saved before is there", want)

# ---- as a person does it ----
js("send('open','agenda');0"); wait(lambda: page() == "agenda"); time.sleep(.6); r = rect("form input[name=title]"); fi.click(*r[:2]); fi.type("typed"); fi.key(ENTER); fi.key(ESC); fi.key(ESC); want.append("typed")
wait(lambda: page() == "idle"); same("typed, Return and Escape at once", want)
js("send('open','agenda');0"); check("the page lists it when it opens again", wait(lambda: page() == "agenda" and all(t in text() for t in want), 4), text())

# ---- no pause: add, go away, come back, add ----
lost = drive("const lost=[];for(let i=0;i<12;i++){await to('agenda');add('go '+i);await to(i%2?'home':'idle');if(entries.filter(e=>e.title.startsWith('go ')).length!==i+1)lost.push(i)}return lost"); want += [f"go {i}" for i in range(12)]
check("each one is on the next page at once", lost == [], lost); same("add, leave and return, 12 times", want)
drive("await to('agenda');add('left 1');send('open','idle');send('open','agenda');await until(()=>form());add('left 2');send('open','home');await to('agenda');add('left 3')"); want += ["left 1", "left 2", "left 3"]; same("edits while the page is changing", want)
drive("for(let i=0;i<20;i++){add('fast '+i);if(i%3===0)await new Promise(r=>setTimeout(r,i))}"); want += [f"fast {i}" for i in range(20)]; same("20 edits in a row", want)
drive("send('open','agenda');await to('agenda');add('standup',{time:'10:00',endTime:'10:15'});add('after it')"); want += ["standup", "after it"]; same("a meeting and a task", want); check("each is what it was", [e["kind"] for e in kept()["entries"][-2:]] == ["meeting", "task"], kept()["entries"][-2:])

# ---- ticks and removals ----
done = lambda t: [bool(e.get("done")) for rows in (shown(), kept()["entries"]) for e in rows if e["title"] == t]
wrong = []
for n in range(12):  # Often, because a file that is written twice at once is only sometimes wrong.
    drive("await to('agenda');const b=await until(()=>row('tick','typed'));for(let i=0;i<21;i++)b.click();send('open','idle')")
    if not wait(lambda: done("typed") == [n % 2 == 0] * 2, 1.5): wrong.append((n, done("typed")))
check("21 quick ticks end as the last one, 12 times", not wrong, wrong); same("and nothing else changed", want)
drive("for(let i=0;i<8;i++){await to('agenda');(await until(()=>row('tick','typed'))).click();await to('idle')}"); check("8 ticks with the page closing between them end open", wait(lambda: done("typed") == [False, False]), done("typed")); same("and all are there", want)
drive("await to('agenda');for(const t of ['go 3','fast 7','before']){(await until(()=>row('remove',t))).click();await until(()=>!row('remove',t))}add('new one');send('open','home')"); want = [t for t in want if t not in ("go 3", "fast 7", "before")] + ["new one"]
same("three removed and one added: only those are gone", want); drive("await to('agenda');add('one more')"); want.append("one more"); same("they stay gone after the next save", want)

# ---- memos beside tasks ----
drive("for(let i=0;i<5;i++){pendingTool='Memos';await to('tools');const m=await until(()=>root.querySelector('#memo'));m.value='memo '+i;toolAction('addMemo','');await to('agenda');add('with memo '+i)}"); want += [f"with memo {i}" for i in range(5)]
memos = [f"memo {i}" for i in range(4, -1, -1)] + ["old memo"]; check("memos and tasks do not push each other out", wait(lambda: js("journal.memos") == memos == kept()["journal"]["memos"]), (js("journal.memos"), kept()["journal"])); same("and the tasks", want)

# ---- an answer from before the last save ----
check("a page does not take an older list", js("(()=>{const mine=JSON.stringify([entries,journal]);update({...data,entries:[],journal:{},edits:{save:edits.save-1,journal:edits.journal-1}});return mine===JSON.stringify([entries,journal])})()"))
check("a host that counts nothing is believed, as on a Mac", js("(()=>{const now=data,e=entries;update({...now,edits:undefined,entries:[{kind:'task',title:'theirs'}]});const t=entries.map(e=>e.title);update({...now,edits:undefined,entries:e});return t.join()})()") == "theirs"); same("and back", want)
js("entries.push({kind:'task',title:'x'.repeat(2100000)});send('save',entries);0"); same("a list that is too long is refused, and the page shows what is saved", want)

# ---- the page, the pill and the machine stop ----
js("send('open','agenda');0"); wait(lambda: page() == "agenda" and js("!!root.querySelector('form')")); drive("add('last words')"); want.append("last words"); ups = state()["crashes"]; ask({"stop": 1}); wait(lambda: state().get("crashes", 0) > ups and state().get("ready"), 15); same("a page that dies after a save", want, 8)
drive("await to('agenda');add('after the crash')"); want.append("after the crash"); same("the new page adds to it", want)
drive("await to('agenda');add('host dies')"); want.append("host dies"); was = procs("tests/web/probe.py"); time.sleep(.1); os.kill(was[0], signal.SIGKILL); wait(lambda: procs("tests/web/probe.py") != was and state().get("ready"), 20); same("a host that is killed", want, 8)
js("window.__old=1;0"); drive("await to('agenda');add('reload')"); want.append("reload"); put(PILL + "/Theme.qml", open(PILL + "/Theme.qml").read() + "\n"); check("Quickshell reloads", wait(lambda: state().get("ready") and js("window.__old??0") == 0, 25)); same("a reload right after a save", want, 8)
drive("await to('agenda');add('after the reload')"); want.append("after the reload"); same("and the next save", want)
quit(p); before = kept(); p = up(); same("a new start", want); check("with the memos", js("journal.memos") == memos); drive("await to('agenda');add('next day')"); want.append("next day"); same("and one more", want); quit(p)

# ---- a recording ----
before = open(web).read(); p = up(DEMO="true"); check("DEMO shows nothing of it", js("[entries.length,Object.keys(journal).length]") == [0, 0], js("[entries,journal]")); drive("await to('agenda');add('demo');journal.memos=['demo'];saveJournal()"); time.sleep(.5); quit(p); check("and changes nothing", open(web).read() == before)
now = json.load(open(settings)); check("the settings are as they were", now == liked, {k: (liked.get(k), now[k]) for k in now if now[k] != liked.get(k)})
bad = [l for l in open(OUT + "qs.log").read().splitlines() if ("WARN" in l or "ERROR" in l) and "WebPill" in l or "Traceback" in l]; check("no warnings", not bad, bad[:5]); finish()
