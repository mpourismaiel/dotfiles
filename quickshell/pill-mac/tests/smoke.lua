-- Run from the checkout via hs -c. Never writes user entries.
local pages = {"home","windows","weather","agenda","calendar","finance","clipboard","inbox","emoji","done","appearance","idle"}
local probe = [[
(() => {
 const p=root.className
 if (countLabel(1,"commit")!=="1 commit" || countLabel(0,"task")!=="0 tasks") return "counts"
 if (!root.innerText.trim() || document.documentElement.scrollWidth>innerWidth+1) return 'layout'
 if (p==='home' && new Set(data.icons).size!==4) return 'icons'
 if(p==='weather'){
   const slider=root.querySelector(".scrub input")
   for(const hour of [0,12,19]){
     slider.value=hour
     slider.dispatchEvent(new Event("input",{bubbles:true}))
     if(previewHour!==hour || !root.querySelector(".landscape")) return "sky preview"
   }
   root.querySelector('[data-action=live]').click()
   if(previewHour!==null) return "live sky"
 }
 if(p==='calendar' && !hidden){
   const saved=remote, local=entries
   const at=t=>+new Date(selected+"T"+t)
   try{
     remote={labels:["Work","Home"],calendar:{events:[
       {start:at("10:00"),end:at("11:00"),title:"Demo",account:"Work"},
       {start:at("00:00"),end:at("23:59"),allDay:true,title:"Holiday",account:"Home"}
     ]}}
     entries=[{kind:"meeting",date:selected,time:"09:00",endTime:"09:30",title:"Sync"}]
     render()
     updateMeetingStates(at("10:15"))
     const previousMeeting=viewedMeeting
     try{
       viewedMeeting=meetingRows[1]
       if(meetingDetail().includes("meetingNotes"))return "empty notes"
       viewedMeeting={...viewedMeeting,notes:"First\n<img src=x> & second"}
       const test=document.createElement("div")
       test.innerHTML=meetingDetail()
       if(test.querySelector("img") || test.querySelector(".meetingNotes")?.textContent!==viewedMeeting.notes)return "meeting notes"
     }finally{viewedMeeting=previousMeeting}
     const cards=root.querySelectorAll(".eventCard")
     if(cards.length!==2 || !root.querySelector(".occasionRow")?.textContent.includes("Holiday"))return "all day"
     if(!root.querySelector(".grid .selected .occasion") || !root.querySelector(".grid .selected .meeting.source0"))return "markers"
     if(getComputedStyle(cards[0]).backgroundColor===getComputedStyle(cards[1]).backgroundColor)return "meeting colors"
     if(!cards[0].classList.contains("past") || !cards[0].querySelector("button"))return "local meeting"
     if(!cards[1].textContent.includes("In progress") || cards[1].querySelector(".eventTimes span").textContent!=="11:00")return "time range"
     updateMeetingStates(at("09:52"))
     if(!cards[1].textContent.includes("Starts in 8 min"))return "upcoming"
     const aside=root.querySelector("aside")
     if(aside.scrollWidth>aside.clientWidth+1)return "meeting overflow"
   }finally{remote=saved;entries=local;render()}
 }
 if (p==='calendar' ||p==='finance'){
   const swap=root.querySelector('[data-action=swap]')
   const original=jal
   swap.click()
   if (jal===original||root.querySelectorAll('.grid button').length!==42) return 'dates'
   root.querySelector('[data-action=swap]').click()
   if(root.querySelector('aside').offsetLeft<=root.querySelector('.grid').offsetLeft) return 'aside'
 }
 return p
})()
]]
local errors = {}
local function step()
    if pill.result~="running" then return end -- check.sh was stopped
    local name = table.remove(pages,1)
    if not name then
        pill.result = #errors==0 and "PASS" or table.concat(errors,", ")
        return
    end
    pill.show(name)
    pill.probeTimer=hs.timer.doAfter(.65,function()
    pill.view:evaluateJavaScript(probe,function(value,err)
        if value ~= name then table.insert(errors,name.."="..tostring(value)..hs.inspect(err)) end
        step()
    end)
    end)
end
pill.result="running"
step()
