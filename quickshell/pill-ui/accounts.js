// Run in macOS JavaScript for Automation. Account identifiers arrive on stdin.
ObjC.import("EventKit");
// Prefer a conference URL over other links in the invitation.
function conferenceLink(fields) {
  let fallback;
  for (const [index,field] of fields.entries()) {
    const urls=String(field||"").replace(/&amp;/gi,"&").match(/https:\/\/[^\s<>"'\\]+/gi)||[];
    for (const candidate of urls) {
      const url=candidate.replace(/[.,;!?\])}]+$/,"");
      const parts=/^https:\/\/([a-z0-9.-]+)(\/[^?#]*)?/i.exec(url);
      if(!parts || !/^https:\/\/[a-z0-9.-]+(?:\/|$)/i.test(url))continue;
      const host=parts[1].toLowerCase(), path=parts[2]||"";
      if (/^meet\.google\.com$/.test(host) && /^\/(?:[a-z]{3}-[a-z]{4}-[a-z]{3}|lookup\/[^/]+)/i.test(path)
        || /(^|\.)zoom\.(us|com)$/.test(host) && /^\/(j|s|my|wc)\//i.test(path)
        || /^teams\.(microsoft\.com|live\.com|cloud\.microsoft)$/.test(host) && /^\/(l\/meetup-join|meet|join)\//i.test(path)
        || /(^|\.)webex\.com$/.test(host) && /\/(meet|join|j\.php)/i.test(path)
        || /^(meet\.jit\.si|whereby\.com|meet\.goto\.com|chime\.aws)$/.test(host) && path.length>1)
        return {link:url,conference:true};
      if (!fallback && index<2)fallback={link:url===("https://"+parts[1])?url+"/":url,conference:false};
    }
  }
  return fallback||{};
}
function eventLink(event){
  const fields=[];
  for(const field of ["URL","location","notes"]){
    try{
      const value=event[field];
      fields.push(ObjC.unwrap(field==="URL"?value.absoluteString:value)||"");
    }catch(_){fields.push("")}
  }
  const result=conferenceLink(fields);
  const place=String(fields[1]).trim();
  if(place)result.location=place.slice(0,300);
  const notes=String(fields[2]).trim();
  if(notes)result.notes=notes;
  return result;
}
function calendarData(accounts, request) {
  const store = $.EKEventStore.alloc.init;
  const status = () => Number($.EKEventStore.authorizationStatusForEntityType(0));
  if (request && status()===0) {
    store.requestFullAccessToEventsWithCompletion((ok,error)=>{});
    const limit=Date.now()+60000;
    while(status()===0 && Date.now()<limit) delay(.25);
  }
  if (status()!==3) return {status:"permission",events:[]};
  const now=new Date(), start=new Date(now), end=new Date(now);
  start.setMonth(now.getMonth()-3); end.setMonth(now.getMonth()+12);
  const asDate=d=>$.NSDate.dateWithTimeIntervalSince1970(d.getTime()/1000);
  const cals=store.calendarsForEntityType(0);
  const events=[], connected=[];
  for(let i=0;i<cals.count;i++){
    const c=cals.objectAtIndex(i);
    const labels=[ObjC.unwrap(c.source.title),ObjC.unwrap(c.title)].map(x=>String(x).trim().toLowerCase());
    const match=accounts.find(a=>labels.includes(a.email.toLowerCase()) ||
      (a.source && labels[0]===a.source.toLowerCase()));
    if(!match)continue;
    if(!connected.includes(match.label))connected.push(match.label);
    const predicate=store.predicateForEventsWithStartDateEndDateCalendars(asDate(start),asDate(end),$.NSArray.arrayWithObject(c));
    const results=store.eventsMatchingPredicate(predicate);
    for(let j=0;j<results.count;j++){
      const event=results.objectAtIndex(j);
      if(Number(event.status)===3)continue;
      events.push(Object.assign(event.allDay?{}:eventLink(event),{uid:ObjC.unwrap(event.calendarItemExternalIdentifier)||"",account:match.label,title:ObjC.unwrap(event.title)||"Busy",
        start:Number(event.startDate.timeIntervalSince1970)*1000,
        end:Number(event.endDate.timeIntervalSince1970)*1000,allDay:!!event.allDay}));
    }
  }
  return {status:"ready",events:events.sort((a,b)=>a.start-b.start),connected};
}
function mailData(accounts,request) {
  const mail=Application("Mail");
  if(!mail.running()&&!request)return {status:"closed",inboxes:[]};
  if(!mail.running())mail.launch();
  const inboxes=[];
  for(const account of mail.accounts()){
    const addresses=account.emailAddresses().map(x=>x.toLowerCase());
    const match=accounts.find(a=>addresses.includes(a.email.toLowerCase()));
    if(!match)continue;
    const inbox=account.mailboxes().find(b=>b.name().toLowerCase()==="inbox");
    if(!inbox)continue;
    const messages=[];
    const unread=inbox.unreadCount();
    const total=inbox.messages.length;
    for(let i=0;i<Math.min(3,total);i++){
      const m=inbox.messages[i];
      messages.push({subject:m.subject()||"(no subject)",sender:m.sender(),unread:!m.readStatus()});
    }
    inboxes.push({label:match.label,unread,messages});
  }
  return {status:"ready",inboxes};
}
function run(argv) {
  // A streaming hs.task keeps stdin open. Read the framed JSON directly.
  const stdin=$.NSFileHandle.fileHandleWithStandardInput;
  const bytes=$.NSMutableData.data;
  let input="";
  while(!input.endsWith("\n")){
    const block=stdin.availableData;
    if(!block.length)break;
    bytes.appendData(block);
    input=ObjC.unwrap($.NSString.alloc.initWithDataEncoding(bytes,$.NSUTF8StringEncoding))||"";
  }
  const accounts=JSON.parse(input);
  let result={};
  for(const [key,fetch] of [["calendar",calendarData],["mail",mailData]]){
    if(argv[1] && argv[1]!==key)continue;
    try {result[key]=fetch(accounts,argv[0]===key);}
    catch(e){result[key]={status:"error",code:e.errorNumber||0};}
  }
  return JSON.stringify(result);
}
