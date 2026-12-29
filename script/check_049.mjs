import assert from "node:assert/strict";
import fs from "node:fs";
import {money,localDate,stamp,clock,duration,seatRows,activeCatalog,formField as field,makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component{constructor(args){this.args=args;}willDestroy(){}}
const requests=[];
const ajax=async(url,opts)=>{requests.push([url,opts]);if(url.includes("reward-options"))return {rules:Number(opts.data.fish_type_id)===5?[{id:6,kind:"flip",fish_type_id:5,name:"Bú bình",amount:350000,schedule:{price_unit:"head"}}]:[]};return {audits:[],audit_page:1,audit_size:20,audit_total:0};};
const Manager=new Function("Component","money","localDate","stamp","clock","duration","seatRows","activeCatalog","field","makeRequest","ajax",js)(Component,money,localDate,stamp,clock,duration,seatRows,activeCatalog,field,makeRequest,ajax);
globalThis.window={confirm:()=>true,matchMedia:()=>({matches:false})};
globalThis.requestAnimationFrame=()=>0;globalThis.document={hidden:false};
const m=new Manager({model:{ponds:[],user_id:1}});
try{
 const enabled=Object.fromEntries(m.moduleRows.map(r=>[r.key,true]));
 m.pondId="4";m.now=Date.parse("2026-12-28T09:05:00+07:00");
 const types=[{id:5,name:"Trắm đen",catalog_active:true,catalog_group:"black",tracking_unit:"head",inventory_ready:true,lake:20,trang:5},{id:9,name:"Cá chép",catalog_active:true,catalog_group:"carp",tracking_unit:"gram",inventory_ready:true,lake:1000,trang:500}];
 const catchRow={id:7,visit_id:21,seat:1,guest:"Anh A",fish_type_id:5,species:"Trắm đen",quantity:1,grams:2000,at:"2026-12-28T02:00:00Z",outcome:"reported",editable:true,image_ids:[54]};
 const visit={id:21,seat:1,guest_name:"Anh A",started_at:"2026-12-28T01:00:00Z",ends_at:"2026-12-28T05:00:00Z",balance:300000,catches:[{id:7,fish_type_id:5,species:"Trắm đen",quantity:1,grams:2000}],visit_reward_summary:{total:350000,offset:300000,cash:0,pending:50000,gift_count:0},visit_reward_rows:[{id:"claim-7",claim_id:7,name:"Bú bình",balance:50000,visit_due:0,at:catchRow.at}]};
 m.data={pond:{id:4,name:"Hồ thử"},profile:{seat_count:3,revision:2,warning_minutes:30},visits:[visit],bookings:[],customers:[],categories:[],products:[],plans:[],live_events:[],summary:{occupied:1},extension:{release:"0.4.9.1",owner:true,enabled,types,members:[],nav:m.navOrder.map(r=>r.id),quick:m.quickOrder.map(r=>r.id),daily_log:{total:2,groups:[{name:"Trắm đen",quantity:1},{name:"Cá chép",quantity:2}],rows:[catchRow,{...catchRow,id:8,species:"Cá chép",quantity:2,guest:"",fish_type_id:9}]},rules:[{id:6,kind:"flip",fish_type_id:5,name:"Bú bình",amount:350000,active:true,schedule:{price_unit:"head"}}]}};

 m.selected=1;m.sendPending=async()=>{};
 assert.equal(m.settingsReady,true);
 m.data.extension={...m.data.extension,fish_groups:[{id:"black",name:"Trắm đen lớn",color:"purple"},{id:"g2",name:"Hồ tổng hợp",color:"teal"}],
   rules:[...m.data.extension.rules,{id:11,kind:"ring",name:"Khuyên đỏ",fish_group_ids:["black","g2"],track_stock:true,sample_image_id:99,ring_lake:4,ring_store:2,ring_awarded:8,amount:500000}]};
 assert.equal(m.catalogGroups[0].label,"Trắm đen lớn");
 assert.equal(m.catalogGroups[0].rows[0].flipRows[0].amountLabel,"350,000đ");
 assert.equal(m.catalogGroups.at(-1).label,"Chưa phân nhóm");
 m.openForm("save_fish_group",m.fishGroupRows[0]);m.draft={...m.draft,name:"Trắm đen"};await m.save({preventDefault(){}});
 assert.equal(JSON.parse(m.pending.payload).group_id,"black");m.pending=null;m.reset();
 m.removeFish(m.catalogGroups[0].rows[0]);assert.equal(m.pending.operation,"delete_fish_catalog");m.pending=null;m.reset();
 m.openForm("save_reward_rule",m.ringRules[0]);assert.equal(m.ringPhotoForm,true);assert.ok(m.ringSample.endsWith("/99"));
 assert.equal(m.draft.ring_group_black,true);assert.equal(m.draft.ring_group_g2,true);
 assert.ok(m.fields.some(x=>x.name==="track_stock"));
 await m.save({preventDefault(){}});
 assert.deepEqual(JSON.parse(m.pending.payload).fish_group_ids,["black","g2"]);assert.equal(JSON.parse(m.pending.payload).track_stock,true);
 m.pending=null;m.reset();
 m.openForm("ring_stock",m.ringRules[0]);m.draft={...m.draft,action:"attach",quantity:2,note:"Gắn lại"};await m.save({preventDefault(){}});
 assert.equal(m.pending.operation,"ring_stock");assert.equal(JSON.parse(m.pending.payload).quantity,2);m.pending=null;m.reset();
 m.data.plans=[{id:3,name:"Ca 5h",minutes:300,price:250000,active:true,group_id:"p"}];m.data.plan_groups=[{id:"p",name:"Ngày bồi",color:"green"}];
 m.openForm("save_plan",m.groupedPlans[1].newPlan);assert.equal(m.draft.group_id,"p");m.reset();
 m.removePlan(m.plans[0]);assert.equal(m.pending.operation,"delete_plan");m.pending=null;m.reset();
 m.selected=2;
 m.openForm("book_calendar");assert.equal(m.bookingForm049,true);assert.ok(m.fields.some(x=>x.name==="arrival_clock"));assert.ok(!m.fields.some(x=>x.name==="arrival_at"));
 m.draft={...m.draft,arrival_day:"2026-12-29",arrival_clock:"14:30",manual_booking_end:false};
 assert.ok(m.bookingEndEstimate.includes("19:30"));await m.save({preventDefault(){}});
 assert.equal(JSON.parse(m.pending.payload).arrival_at,"2026-12-29T14:30");assert.equal(JSON.parse(m.pending.payload).ends_at,"");m.pending=null;m.reset();
 m.openForm("book");m.draft={...m.draft,guest_name:"Anh B",arrival_day:"2026-12-29",arrival_clock:"26:00"};await m.save({preventDefault(){}});assert.equal(m.pending,null);assert.ok(m.error.includes("24h"));
 m.draft={...m.draft,arrival_clock:"15:00"};await m.save({preventDefault(){}});assert.equal(JSON.parse(m.pending.payload).arrival_at,"2026-12-29T15:00");m.pending=null;m.reset();
 m.openForm("add_expense");assert.equal(m.fields.find(x=>x.name==="credit_amount").hidden,true);m.changeField("category",{target:{value:"rung",type:"select"}});assert.equal(m.fields.find(x=>x.name==="credit_amount").hidden,false);m.reset();
 m.business={cash:{received:500000,cash_expense:200000,cash_net:300000},daily:[{day:"2026-12-29",received:500000,expense:200000}],previous_cash:{from:"2026-12-28",to:"2026-12-28",received:100000,spent:50000,net:50000},peak_hours:[{hour:9,count:4}]};
 assert.equal(m.businessDaily[0].outBar,40);assert.equal(m.previousCash.change,"250,000đ");assert.equal(m.businessPeak[0].label,"09:00 – 09:59");
 m.report={summary:{paid:300000,expenses:100000},payments:[{id:1,visit_id:11,amount:100000,actor:"anhA"}]};assert.equal(m.reportMetricGroups[0].rows[2].value,"200,000đ");m.reportQuery049="anhA";assert.equal(m.reportPayments049.length,1);m.reportQuery049="xyz";assert.equal(m.reportPayments049.length,0);
 const inv=source.split("{{else if this.showInventory}}")[1].split("{{else if this.showSettings}}")[0];
 assert.ok(!inv.includes("Bảng giá lật vợt"));assert.ok(!inv.includes("Khuyên trên cá"));
 const settings=source.split("{{else if this.showSettings}}")[1];assert.ok(settings.includes("Danh mục cá &amp; giá lật vợt"));assert.ok(settings.includes("Khuyên trên cá"));
 console.log("PASS 049: custom groups, safe delete command, fish prices, multi-group rings + sample + stock command, plan group prefill, booking 24h and validation, conditional expense, report grouping/chart/filters, move of catalog.");
}finally{m.willDestroy();}
