import assert from "node:assert/strict";
import fs from "node:fs";
import {money,localDate,stamp,clock,duration,seatRows,activeCatalog,formField as field,makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component{constructor(args){this.args=args;}willDestroy(){}}
const Manager=new Function("Component","money","localDate","stamp","clock","duration","seatRows","activeCatalog","field","makeRequest","ajax",js)(Component,money,localDate,stamp,clock,duration,seatRows,activeCatalog,field,makeRequest,async()=>({}));
globalThis.window={confirm:()=>true,matchMedia:()=>({matches:false})};globalThis.requestAnimationFrame=()=>0;globalThis.document={hidden:false};
const tournament={id:3,title:"Giải thử",mode:"live",status:"open",capacity:130,ends_at_iso:"2027-01-01T05:00:00Z",excluded_seats:Array.from({length:19},(_,i)=>i+1)};
const data={profile:{seat_count:130},integration_available:true,live_events:[tournament],bookings:[],visits:[]};
const manager=new Manager({model:{ponds:[],user_id:1}});
try{
  manager.now=Date.parse("2027-01-01T01:00:00Z");manager.data=data;manager.selected=1;
  assert.equal(manager.eventChoices.length,0);assert.equal(manager.receiveEvents[0].label,"Không liên kết giải");
  manager.selected=20;assert.equal(manager.eventChoices[0].value,"3");
  const embedded=Object.create(manager);Object.defineProperty(embedded,"args",{value:{embedded:true,programInfo:tournament}});Object.defineProperty(embedded,"programId",{value:"3"});
  assert.equal(embedded.eventBlockReason(1),"Ô này không tham gia giải. Nhận ô độc lập ở sơ đồ hồ nếu cần.");assert.equal(embedded.eventBlockReason(20),"");
  embedded.selected=19;assert.equal(embedded.eventChoices.length,0);assert.equal(embedded.preselectEvent,"");
  embedded.selected=130;assert.equal(embedded.eventChoices[0].value,"3");
  embedded.data={...data,live_events:[]};assert.match(embedded.eventBlockReason(19),/không tham gia giải/);assert.equal(embedded.eventBlockReason(20),"");
  console.log("PASS 0425: excluded seats in 130-seat pond, standalone receive and embedded fallback; non-tournament receive remains available");
}finally{manager.willDestroy();}
