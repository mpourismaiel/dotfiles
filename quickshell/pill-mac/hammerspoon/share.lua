-- Says when any app starts or stops capturing the screen: a call that shares it, a recorder
-- or a remote desktop. macOS has no public notice for this, so a small script asks the
-- window server once a second. One still picture is too short to count.
return function(hs,changed)
    local script=[=[
ObjC.import("Foundation");
ObjC.bindFunction("CGSIsScreenWatcherPresent",["bool",[]]);
ObjC.bindFunction("getppid",["int",[]]);
const parent=$.getppid(), out=$.NSFileHandle.fileHandleWithStandardOutput;
let last=false, streak=0;
while($.getppid()===parent){
  const now=!!$.CGSIsScreenWatcherPresent();
  streak=now===last?0:streak+1;
  if(streak===2){last=now;streak=0;out.writeData($(now?"1\n":"0\n").dataUsingEncoding($.NSUTF8StringEncoding))}
  delay(1);
}]=]
    local api={}
    local task,again,stopped
    local function start()
        task=hs.task.new("/usr/bin/osascript",function()
            task=nil
            if not stopped then changed(false);again=hs.timer.doAfter(60,start) end
        end,function(_,out)
            local last=(out or ""):match("([01])%s*$")
            if last then changed(last=="1") end
            return true
        end,{"-l","JavaScript","-e",script})
        if task then task:start() end
    end
    function api.stop() stopped=true;if again then again:stop() end if task then task:terminate() end end
    start()
    return api
end
