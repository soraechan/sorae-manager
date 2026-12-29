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

 const ev={preventDefault(){}}, change=(name,value)=>m.changeField(name,{target:{type:"text",value}});
 m.openForm("record_catch");
 assert.equal(m.compact0410,true);
 assert.equal(m.fields.find(x=>x.name==="quantity").compactClass,"sm0410-half");
 assert.equal(m.fields.find(x=>x.name==="grams").compactClass,"sm0410-half");
 assert.equal(m.fields.find(x=>x.name==="note").hidden,true);
 m.stepField0410("quantity",1);assert.equal(Number(m.draft.quantity),2);
 m.toggleAdvanced();assert.equal(m.fields.find(x=>x.name==="note").hidden,false);
 m.toggleTime0410();assert.equal(m.timeExpanded0410,true);m.reset();
 m.openForm("edit_session");
 assert.equal(m.startClock0410,"08:00");
 change("start_clock0410","25:00");assert.equal(m.saveBlocked,true);
 change("start_clock0410","23:30");change("end_day","2026-12-29");change("end_clock0410","02:15");change("reason","Test");
 assert.equal(m.validEditClock0410,true);
 await m.save(ev);
 let payload=JSON.parse(m.pending.payload);
 assert.equal(payload.started_at,"2026-12-28T23:30");assert.equal(payload.ends_at,"2026-12-29T02:15");
 assert.ok(!Object.hasOwn(payload,"start_clock0410"));m.pending=null;m.reset();
 m.openForm("quick_reward",{kind:"flip"});
 // Legacy fixture is intentional: other regression tests exercise server-backed price matching.
 m.draft={...m.draft,fish_type_id:5,reward_rule_id:"6",method:"offset",confirmed:true};
 assert.deepEqual(m.fields.slice(0,6).map(x=>x.name),["fish_type_id","reward_rule_id","quantity","grams","catch_id","method"]);
 assert.ok(m.fields.slice(0,6).every(x=>x.compactClass==="sm0410-half"));
 assert.equal(m.quickPayout0410.payout,"50,000đ");assert.equal(m.quickPayout0410.afterDue,"0đ");m.reset();
 m.data.extension.rules.push({id:8,kind:"ring",fish_type_id:5,name:"Khuyên đỏ",amount:50000,active:true,track_stock:true});
 m.openForm("quick_reward",{kind:"ring"});m.draft={...m.draft,fish_type_id:5,reward_rule_id:"8"};
 assert.deepEqual(m.fields.slice(0,2).map(x=>x.name),["fish_type_id","reward_rule_id"]);
 assert.ok(m.fields.find(x=>x.name==="ring_outcome"));assert.equal(m.fields.find(x=>x.name==="quantity").hidden,true);m.reset();
 m.openForm("grant_visit_reward");assert.equal(m.fields.find(x=>x.name==="amount").rewardPresets,true);m.reset();
 const make=(id,status,day)=>({id,status,seat:id,started_at:day+"T02:00:00Z",closed_at:status==="open"?null:day+"T04:00:00Z",balance:250000,subtotal:250000,paid_amount:0,award_credit:0,deposit_credit:0,fish_credit:0,debt_waiver:0,discount:0});
 m.billBoard={revision:2,today:"2026-12-28",yesterday:"2026-12-27",page:1,total:3,rows:[make(1,"open","2026-12-28"),make(2,"released","2026-12-27"),make(3,"open","2026-12-20")]};
 assert.deepEqual(m.billVisible0410.map(x=>x.id),[1,3]);
 m.billSelect(true);assert.deepEqual(m.billIds,[1,3]);m.toggleBillYesterday0410();m.billSelect(true);assert.deepEqual(m.billIds,[1,3,2]);
 m.toggleBillYesterday0410();assert.deepEqual(m.billIds,[1,3]);m.billCheck(2,{target:{checked:true}});assert.deepEqual(m.billIds,[1,3]);
 m.billFilter="debt";assert.equal(m.billPeriod0410,"all");assert.equal(m.billVisible0410.length,3);
 m.billFilter="all";m.billAppliedQuery="#2";assert.equal(m.billPeriod0410,"all");
 const embedded=Object.create(m);Object.defineProperty(embedded,"args",{value:{embedded:true}});embedded.form={op:"edit_session"};assert.equal(embedded.compact0410,false);
 console.log("PASS 0410: compact form groups and optional fields, session validation and overnight serialization, flip/ring prices and fields, gift presets, recent invoice grouping and selection, embedded guard.");
}finally{m.willDestroy();}
