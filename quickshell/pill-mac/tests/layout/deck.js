// Sample data for the deck. Query: deck= tab, deck or private, look=, bar=, desks=.
{
const Q=new URLSearchParams(location.search),mode=Q.get("deck")||"deck",n=+(Q.get("desks")||4);
const art=(c,p)=>"data:image/svg+xml,"+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect x="4" y="4" width="56" height="56" rx="14" fill="'+c+'"/><path d="'+p+'" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/></svg>');
const app=[art("#e8632b","M20 32h24M32 20v24"),art("#5b56d6","M18 44V22l14 13 14-13v22"),art("#23282e","M18 23l10 9-10 9M34 42h13"),art("#2b63c9","M17 20h30v20H30l-8 8v-8h-5z"),art("#1f9d63","M20 34l8 8 16-20")];
const names=["Personal","Work","Studio","Desktop 4","Writing with a long name","Desktop 6"];
const titles=["Garden show checklist","Inbox (4)","Terminal: web server","Rosa P.: can you take a look before lunch?","A very long document title that will never fit on one line of this column","Design board"];
const win=(k,i)=>Array.from({length:k},(_,j)=>({id:i*10+j,title:titles[(i+j)%6],icon:app[(i+j)%5],app:"App"}));
const letters=[{subject:"Sprint notes and next steps",unread:true},{subject:"Your train ticket for Tuesday",unread:true},{subject:"Garden show checklist"},{subject:"Minutes"}];
setLook({look:Q.get("look")||"editorial",bar:Q.get("bar")||"capsules"});
draw({mode:"tab",desks:[]});
draw({mode:mode==="private"?"deck":mode,selected:+(Q.get("shown")||2),private:mode==="private",editor:true,
  desks:names.slice(0,n).map((name,i)=>({id:i+1,name,active:i===1,account:i<3&&mode!=="private"?name:undefined,unread:i===0?128:i===1?4:undefined,windows:win([3,5,1,0,11,2][i],i),icons:app.slice(0,[3,5,1,0,5,2][i])})),
  accounts:{Personal:{tabs:[],webmail:true},Work:{webmail:true,mail:{unread:4,messages:letters},tabs:titles.concat(titles).map((title,i)=>({id:i,title,selected:i===1}))},Studio:{tabs:[{id:1,title:"Design board",mail:true}],mail:{messages:[]}}}});
if(Q.get("deck")==="tab")document.body.style.background="none";
}
