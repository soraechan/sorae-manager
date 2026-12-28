import assert from "node:assert/strict";
import fs from "node:fs";
import {money,localDate,stamp,clock,duration,seatRows,activeCatalog,formField as field,makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component{constructor(args){this.args=args;}willDestroy(){}}
const Manager=new Function("Component","money","localDate","stamp","clock","duration","seatRows","activeCatalog","field","makeRequest","ajax",js)(Component,money,localDate,stamp,clock,duration,seatRows,activeCatalog,field,makeRequest,async()=>({}));
globalThis.window={confirm:()=>true,matchMedia:()=>({matches:false})};
globalThis.requestAnimationFrame=()=>0;globalThis.document={hidden:false};
const m=new Manager({model:{ponds:[]}});
const evt=(v,type="text")=>({target:{type,value:v}});
try{
 const enabled=Object.fromEntries(m.moduleRows.map(r=>[r.key,r.enabled]));
 const ext={release:"0.4.5",owner:true,enabled:{...enabled,inventory:true},nav:m.navOrder.map(r=>r.id),quick:m.quickOrder.map(r=>r.id),members:[],staff_actions:["record_catch","managed_catch","pay"],hidden_quick:[],levels:{"1":{label:"Báo cá",permissions:["record_catch","managed_catch"]},"3":{label:"Thu ngân",permissions:["operational_read","pay"]}},types:[{id:1,name:"Cá chép",catalog_active:true,tracking_unit:"gram",inventory_ready:true,low_stock:1000},{id:2,name:"Trắm đen",catalog_active:true,tracking_unit:"head",inventory_ready:true,low_stock:4},{id:3,name:"Cá trắm cỏ",catalog_active:false,tracking_unit:"gram"}]};
 m.data={pond:{id:1,name:"Hồ mẫu",address:"Hà Nội"},profile:{seat_count:5,warning_minutes:30,revision:7},visits:[{id:10,seat:1,started_at:new Date().toISOString(),ends_at:new Date(Date.now()+1800000).toISOString(),balance:10000}],bookings:[],categories:[],products:[],customers:[],plans:[{id:1,name:"Ca thường",active:true,minutes:300,price:100000,group_id:"g"},{id:2,name:"Ca thả",active:true,minutes:300,price:200000}],plan_groups:[{id:"g",name:"Ngày thường",color:"teal"}],live_events:Array.from({length:12},(_,i)=>({id:i+1,status:i%2?"running":"open",title:"Giải "+(i+1),starts_at:new Date(Date.now()+i*3600000).toISOString()})),extension:ext};
 m.sendPending=async()=>{};m.pondId="1";
 assert.equal(m.settingsSections.length,5);assert.equal(m.moduleSections.flatMap(g=>g.rows).length,20);assert.ok(m.nav.every(t=>t.icon&&t.tone));
 m.toggleQuick(m.quickOrder.find(r=>r.id==="report"));assert.equal(m.pending.operation,"save_quick_visibility");assert.deepEqual(JSON.parse(m.pending.payload),{key:"report",hidden:true});m.pending=null;
 m.toggleQuick(m.quickOrder.find(r=>r.id==="pay"));assert.equal(m.pending,null);
 m.data.extension={...ext,hidden_quick:["report","service"]};assert.ok(!m.quickPreview.some(r=>r.id==="report"||r.id==="service"));assert.ok(m.quickPreview.some(r=>r.id==="pay"));
 m.openForm("save_member");assert.equal(m.draft.level,"1");m.changeField("level",evt("3"));assert.equal(m.draft.perm_pay,true);assert.equal(m.draft.perm_record_catch,undefined);m.changeField("perm_record_catch",{target:{type:"checkbox",checked:true}});assert.equal(m.draft.level,"custom");m.reset();
 m.openForm("new_pond");assert.equal(m.draft.seat_count,45);assert.equal(m.draft.warning_minutes,30);assert.ok(m.fields.some(f=>f.name==="seat_count"));m.reset();
 m.openForm("save_fish_catalog");m.changeField("catalog_group",evt("black"));assert.equal(m.draft.unit,"head");m.reset();
 m.openForm("inventory_type",m.inventoryTypes[0]);assert.equal(m.draft.low_stock,1);m.changeField("fish_type_id",evt("2"));assert.equal(m.draft.unit,"head");assert.equal(m.draft.low_stock,4);m.reset();
 m.openForm("record_catch");assert.equal(m.draft.fish_type_id,"");assert.deepEqual(m.catalogChoices.map(o=>o.value),["","1","2"]);m.changeField("fish_type_id",evt("1"));assert.equal(m.catchIsManaged,true);m.changeField("grams",evt("2.345"));await m.save({preventDefault(){}});assert.equal(JSON.parse(m.pending.payload).grams,2345);m.pending=null;m.reset();
 m.openForm("inventory_reconcile",m.inventoryTypes[0]);m.draft={...m.draft,lake:"25.555",trang:"0",reason:"Đối soát"};await m.save({preventDefault(){}});assert.equal(JSON.parse(m.pending.payload).lake,25555);m.pending=null;m.reset();
 assert.equal(m.groupedPlans.find(g=>g.id==="g").rows[0].id,1);m.movePlan(1,1);assert.deepEqual(JSON.parse(m.pending.payload).order,[2,1]);m.pending=null;
 assert.equal(m.liveVisible.length,10);m.pageLive(1);assert.equal(m.liveVisible.length,2);m.filterLive("liveStatus",evt("running"));assert.equal(m.liveVisible.length,6);
 console.log("PASS 045: 5 settings sections, 20 toggles, colored/icon nav, global hide + core protection, role preset/custom, creation fields, catalog selectors, unit switch and exact kg serialization, rate grouping/order, event filtering/paging.");
}finally{m.willDestroy();}
