const assert=require("node:assert/strict"),fs=require("node:fs");
const s=fs.readFileSync(__dirname+"/../assets/javascripts/discourse/components/sorae-manager.gjs","utf8");
const get=(name)=>s.match(new RegExp("  get "+name+"\\(\\)\\{[^\\n]+"))[0];
const methods=["seatStateTabs","seatGroups","filteredSeatRows","seatSearchValid"].map(get).join("\n");
const C=new Function("localTime","return class{"+methods+"}")(()=> "2027-01-02T13:30");
const c=new C();c.profile={seat_count:130};c.seats=Array.from({length:130},(_,i)=>({number:i+1,state:i===0?"occupied":i===1?"ending":i===2?"late":i===3?"reserved":"free",visit:i<3?{ends_at:"x"}:null,time:"10p"}));
c.seatFilter="all";c.seatGroup="all";assert.equal(c.filteredSeatRows.length,130);assert.equal(c.filteredSeatRows[0].time,"13:30");assert.equal(c.seatStateTabs.find(t=>t.key==="fishing").count,3);
c.seatFilter="fishing";assert.equal(c.filteredSeatRows.length,3);c.seatFilter="late";assert.equal(c.filteredSeatRows.length,1);c.seatFilter="free";assert.equal(c.filteredSeatRows.length,126);c.seatGroup="3";assert.equal(c.filteredSeatRows.length,10);assert.equal(c.seatGroups.at(-1).label,"121–130");c.seatSearch="131";assert.equal(c.seatSearchValid,false);c.seatSearch="130";assert.equal(c.seatSearchValid,true);
console.log("PASS 0428: all 130 seats, overlapping fishing filter, status counts, range/search, end time");
