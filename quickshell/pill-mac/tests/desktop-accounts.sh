#!/bin/sh
# Live, read-only checks. Use the installed account configuration.
set -eu
. "$(dirname "$0")/lib.sh"
live 180
trap 'ending; hs -c "pill.bottom.reset();pill.show(\"idle\")"' EXIT
hs -c 'pill.show("windows")'
sleep 1
for attempt in $(seq 1 20); do
  hs -c 'pill.accountReady=false;pill.view:evaluateJavaScript([[remote.mail.status==="ready" && data.tabStatus==="ready"]],function(v)pill.accountReady=v end)'
  sleep .5
  [ "$(hs -c "return pill.accountReady")" = true ] && break
done
for i in 1 2 3; do
  hs -c "pill.deskProbe=nil;pill.view:evaluateJavaScript([=[(()=>{
    const original=data;
    try{
      data={...data,context:data.contexts[$i-1]};
      group=1;render();
      const tabs=Array.from(root.querySelectorAll('.tabLink'));
      const letters=root.querySelectorAll('.deskMail .letter');
      const links=root.querySelectorAll('.deskMail [data-action=tabFocus],.deskMail [data-action=webmail]');
      return [tabs.length,tabs.length>0&&tabs.every(t=>t.querySelector('small').textContent===data.context.account),
        letters.length,links.length,root.querySelectorAll('.windowRow').length,!root.innerText.includes('Launch Firefox')];
    }finally{data=original;render()}
  })()]=],function(v,e)pill.deskProbe=v or e end)"
  sleep .35
  hs -c "local v=pill.deskProbe;print(hs.inspect(v));assert(v[2] and v[4]==1 and v[5]>0 and v[6]);if $i~=2 then assert(v[3]>0) end"
  hs -c "pill.bottom.view:evaluateJavaScript('send(\"deck\",'..hs.spaces.spacesForScreen(hs.screen.primaryScreen())[$i]..')')"
  sleep .9
  hs -c 'pill.bottomProbe=nil;pill.bottom.view:evaluateJavaScript([[show(model.selected);root.querySelectorAll(".columns section").length===3&&/tabs?$/i.test(root.querySelectorAll("h3")[1].textContent)&&root.querySelectorAll("h3")[2].textContent.startsWith("Mail")]],function(v)pill.bottomProbe=v end)'
  sleep .3
  hs -c 'assert(pill.bottomProbe)'
done
