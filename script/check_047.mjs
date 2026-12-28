import assert from "node:assert/strict";
import fs from "node:fs";
import {money,localDate,stamp,clock,duration,seatRows,activeCatalog,formField as field,makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component{constructor(args){this.args=args;}willDestroy(){}}
const calls=[];
const ajax=async(url,opts)=>{calls.push([url,opts]);return url.includes("default-pond")?{default_pond_id:"4"}:url.includes("fish-history")?{page:1,total:51,documents:[]}:{page:1,total:0,visits:[]};};
const Manager=new Function("Component","money","localDate","stamp","clock","duration","seatRows","activeCatalog","field","makeRequest","ajax",js)(Component,money,localDate,stamp,clock,duration,seatRows,activeCatalog,field,makeRequest,ajax);
globalThis.window={confirm:()=>true,matchMedia:()=>({matches:false}),location:{search:"",origin:"https://sorae.vn"}};
globalThis.requestAnimationFrame=()=>0;globalThis.document={hidden:false};
const m=new Manager({model:{ponds:[],user_id:1}});
try{
 const enabled=Object.fromEntries(m.moduleRows.map(r=>[r.key,true]));
 m.pondId="4";m.now=Date.parse("2026-12-28T09:05:00+07:00");
 m.data={pond:{id:4,name:"Hồ thử"},profile:{seat_count:3,revision:2,warning_minutes:30},visits:[{id:21,seat:1,guest_name:"Anh A",started_at:"2026-12-28T01:00:00Z",ends_at:"2026-12-28T05:00:00Z",balance:300000,catches:[{id:7,fish_type_id:5,species:"Trắm đen",quantity:1,grams:2000}]}],bookings:[],customers:[],categories:[],products:[],plans:[],live_events:[],summary:{occupied:1},extension:{release:"0.4.7",owner:true,enabled,types:[{id:5,name:"Trắm đen",catalog_active:true,tracking_unit:"head"}],members:[],nav:m.navOrder.map(r=>r.id),quick:m.quickOrder.map(r=>r.id),rules:[{id:6,kind:"flip",fish_type_id:5,name:"Bú bình",amount:350000,active:true,schedule:{price_unit:"head"}}],daily_log:{total:1,rows:[{id:7,visit_id:21,seat:1,guest:"Anh A",species:"Trắm đen",quantity:1,grams:2000,at:"2026-12-28T02:00:00Z",outcome:"flip"}]},dashboard_order:["operations","finance","fish","alerts"],dashboard_hidden:["finance"],dashboard_finance:{active_due:300000,methods:[]}}};
 m.selected=1;m.sendPending=async()=>{};
 assert.equal(money(250000),"250,000đ");assert.equal(money(0),"0đ");assert.equal(money(1234.0),"1,234đ");
 assert.ok(!m.quickActions.some(r=>["buy","sell"].includes(r.id)));
 assert.equal(m.fishLogRows[0].time,"09:00");assert.equal(m.fishLogRows[0].guest,"Anh A");
 m.fishLogSpecies="Cá chép";assert.equal(m.fishLogRows.length,0);m.fishLogSpecies="";
 m.form={op:"quick_reward",key:"q"};m.draft={kind:"flip",fish_type_id:5,reward_rule_id:"6",catch_id:"7",override_price:"",method:"offset",confirmed:true,occurred_at:"2026-12-28T09:05",grams:2};
 assert.equal(m.quickRewardChoices[0].value,"");
 assert.deepEqual(m.quickRewardSummary,{total:"350,000đ",credit:"300,000đ",remaining:"50,000đ"});
 m.shiftTime("catch",-10);assert.equal(m.draft.occurred_at,"2026-12-28T08:55");assert.equal(m.draft.confirmed,false);
 m.draft={...m.draft,confirmed:true};m.changeMoney("override_price",{target:{value:"400,000",selectionStart:7,setSelectionRange(){}}});assert.equal(m.draft.override_price,"400000");assert.equal(m.draft.confirmed,false);
 assert.equal(m.quickRewardSummary.remaining,"100,000đ");
 assert.equal(m.catchDay,"2026-12-28");assert.equal(m.catchHour,"08:55");
 m.form=null;m.draft={};
 assert.deepEqual(m.dashboardGroups.map(g=>g.id),["operations","fish","alerts"]);
 m.dashboardMove("alerts",-1);assert.equal(m.pending.operation,"save_dashboard");assert.equal(JSON.parse(m.pending.payload).order[2],"alerts");m.pending=null;
 await m.setDefaultPond();assert.equal(m.defaultPond,"4");assert.equal(calls.at(-1)[0],"/quan-ly-ho-cau/default-pond.json");
 assert.equal(m.shortcutPath,"/quan-ly-ho-cau?pond_id=4");
 m.fishHistoryKind="buy";m.fishHistoryStatus="due";m.fishHistoryQuery="Trắm";
 await m.fishHistoryLoad(1);assert.equal(calls.at(-1)[1].data.kind,"buy");assert.equal(calls.at(-1)[1].data.status,"due");assert.ok(m.fishHistoryNext);
 assert.ok(source.includes('this.historySeatPage')&&source.includes('this.proofImages')&&source.includes('this.deleteCustomer'));
 console.log("PASS 047: comma money, quick reward excess, confirmation reset, fish log, 24h input, dashboard, default pond, fish history API pagination and bindings (mock network).");
}finally{m.willDestroy();}
