const assert=require("node:assert/strict"),fs=require("node:fs");
const s=fs.readFileSync(__dirname+"/../assets/javascripts/discourse/components/sorae-manager.gjs","utf8");
const clock=s.split("\n").find(x=>x.startsWith("const normalizeClock432"));
const getter=n=>s.split("\n").find(x=>x.startsWith("  get "+n+"("));
const method=n=>s.split("\n").find(x=>x.startsWith("  @action "+n+"("))?.replace("@action ","");
const C=new Function(clock+";return class{"+["runningReceiveEvents","receiveDefaultEvent","unifiedNameRows","unifiedNamedCount","unifiedValid"].map(getter).join("\n")+["chooseReceiveProgram","setUnifiedName"].map(method).join("\n")+"}")();
const normalize=new Function(clock+";return normalizeClock432")();
for(const [x,y] of [["6:00","06:00"],["6","06:00"],["6:5","06:05"],["630","06:30"],["1830","18:30"],["25:00",""],["06:60",""],["",""]])assert.equal(normalize(x),y);
const c=new C();c.eventOpen=()=>true;c.liveEvents=[{mode:"live",status:"running",id:1},{mode:"live",status:"running",id:2}];c.eventChoices=[{value:"1"},{value:"2"}];c.rankEventId="2";assert.equal(c.receiveDefaultEvent,"2");c.embedded=false;c.rankEventId="";assert.equal(c.receiveDefaultEvent,"1");
c.draft={};c.changeField=(k,e)=>c.draft[k]=e.target.value;c.chooseReceiveProgram("2");assert.equal(c.draft.tournament_id,"2");c.chooseReceiveProgram("");assert.equal(c.draft.tournament_id,"");
for(const n of [15,50,100,130]){c.unifiedIds=Array.from({length:n},(_,i)=>i+1);c.unifiedNames={};for(const k of c.unifiedIds)c.setUnifiedName(k,{target:{value:"Cần thủ "+k}});assert.equal(c.unifiedNamedCount,n);c.unifiedIds=c.unifiedIds.slice(1);assert.equal(c.unifiedNameRows.length,n-1);assert(!c.unifiedNameRows.some(r=>r.n===1));}
c.unifiedPlanRow={id:1};c.unifiedClock="6:00";c.unifiedDay="2027-01-02";c.unifiedEvent="2";assert(c.unifiedValid);c.liveEvents[1].status="settling";assert(!c.unifiedValid);
const rb=fs.readFileSync(__dirname+"/../lib/sorae_manager/operations.rb","utf8");assert(rb.includes('names[n.to_s]'));assert(rb.includes('tournament_id: event_id, plan_id:'));assert(rb.includes('Chế độ nhận ô không khớp giải đấu'));assert(s.includes('payload.receive_mode=payload.tournament_id?"competition":"ordinary"'));
console.log("PASS 0432: flexible clock, selected program, 15/50/100/130-name payload sources, stale program guard, server receipt linkage (offline).");
