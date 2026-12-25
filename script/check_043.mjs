import assert from "node:assert/strict";
import fs from "node:fs";
import {money,localDate,stamp,clock,duration,seatRows,activeCatalog,formField as field,makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component{constructor(args){this.args=args;}willDestroy(){}}
const calls=[];
let fail=false;
const ajax=async(url,opts)=>{calls.push([url,opts]);if(fail)throw new Error("Lỗi thử nghiệm");if(url.includes("/billing/"))return {visit:{...v,id:url.match(/billing\/(\d+)/)[1],lines:[]},payment_count:52,page:opts.data.page};return {visit:v,entries:[],page:1,total:0,rewards:{total:0,offset:0,cash:0,gift_count:0}};};
const Manager=new Function("Component","money","localDate","stamp","clock","duration","seatRows","activeCatalog","field","makeRequest","ajax",js)(Component,money,localDate,stamp,clock,duration,seatRows,activeCatalog,field,makeRequest,ajax);
globalThis.window={confirm:()=>true,matchMedia:()=>({matches:false})};globalThis.requestAnimationFrame=()=>0;
globalThis.document={hidden:false};
const v={id:12,seat:1,status:"open",balance:340000,subtotal:340000,paid_amount:0,award_credit:0,discount:0,deposit_credit:0,fish_credit:0,debt_waiver:0,started_at:"2026-12-25T00:00:00Z",ends_at:"2026-12-25T05:00:00Z",lines:[],catches:[]};
const m=new Manager({model:{ponds:[]}});
m.pondId="1";m.data={pond:{id:1},profile:{seat_count:4,warning_minutes:15,revision:7},visits:[v],bookings:[],categories:[{id:1,name:"Nước uống",active:true},{id:2,name:"Mồi câu",active:true},{id:3,name:"Ngừng",active:false}],products:[{id:11,category_id:1,active:true,name:"Trà đá",price:10000,unit:"Cốc"},{id:22,category_id:2,active:true,name:"Cám",price:0,unit:"Gói"},{id:33,category_id:3,active:true,name:"Ẩn",price:10000,unit:"Gói"}],customers:[],plans:[],live_events:[]};
try{
m.billBoard={rows:[v,{...v,id:99}],revision:7};
await m.toggleBillDetail(12,{type:"click"}); // Ember's appended event must NOT become page.
assert.equal(calls.at(-1)[1].data.page,1);
assert.equal(m.billRows[0].detailOpen,true);assert.equal(m.billRows[1].detailOpen,false);assert.equal(m.billDetail.visit.id,"12");
await m.toggleBillDetail(99);assert.equal(m.billRows[0].detailOpen,false);assert.equal(m.billRows[1].detailOpen,true);
await m.toggleBillDetail(99);assert.equal(m.billDetailId,null);
fail=true;await m.toggleBillDetail(12);assert.equal(m.billRows[0].detailOpen,true);assert.match(m.billDetailError,/Lỗi/);fail=false;
await m.fetchBillDetail(12,2);assert.equal(calls.at(-1)[1].data.page,2);
await m.toggleHistory();assert.equal(m.historyOpen,true);assert.match(calls.at(-1)[0],/visits\/12\/history/);assert.equal(calls.at(-1)[1].data.filter,"all");m.closeVisitHistory();
m.openForm("grant_visit_reward");assert.equal(m.overlayForm,true);assert.equal(m.rewardInvalid,true);
m.setRewardAmount(500000);assert.equal(m.rewardCredit,340000);assert.equal(m.rewardCash,160000);assert.equal(m.rewardRemainingLabel,money(0));assert.equal(m.rewardNeedsPayout,true);
m.changeField("confirmed",{target:{type:"checkbox",checked:true}});assert.equal(m.rewardInvalid,false);
m.changeField("mode",{target:{type:"select-one",value:"cash"}});assert.equal(m.rewardCredit,0);assert.equal(m.rewardCash,500000);assert.equal(m.rewardInvalid,true);
m.changeField("mode",{target:{type:"select-one",value:"offset"}});m.setRewardAmount(200000);assert.equal(m.rewardCredit,200000);assert.equal(m.rewardCash,0);assert.equal(m.rewardRemainingLabel,money(140000));
v.balance=0;assert.equal(m.rewardCash,200000);assert.equal(m.rewardCredit,0);v.balance=340000;
m.changeField("confirmed",{target:{type:"checkbox",checked:true}});m.sendPending=async()=>{};await m.save({preventDefault(){}});
assert.equal(JSON.parse(m.pending.payload).expected_balance,340000);assert.equal(m.pending.operation,"grant_visit_reward");m.pending=null;m.reset();
m.openForm("grant_visit_reward");m.changeField("kind",{target:{type:"select-one",value:"gift"}});assert.deepEqual(m.fields.map(f=>f.name),["kind","gift_name"]);m.changeField("gift_name",{target:{type:"text",value:"2 con gà + 1 thùng bia"}});await m.save({preventDefault(){}});
assert.deepEqual(JSON.parse(m.pending.payload),{visit_id:12,kind:"gift",gift_name:"2 con gà + 1 thùng bia"});m.pending=null;m.reset();
m.addProductToGroup(m.data.categories[1]);assert.equal(m.draft.category_id,2);assert.equal(m.draft.id,undefined);m.reset();
m.openForm("add_services");assert.equal(m.overlayForm,true);assert.equal(m.serviceProducts.length,2);m.searchServices({target:{value:"tra da"}});assert.equal(m.serviceProducts[0].id,11);m.adjustProduct(11,1);m.setGroup("2");m.searchServices({target:{value:""}});m.adjustProduct(22,2);assert.equal(m.cartItems.length,2);assert.equal(m.cartTotal,money(10000));m.adjustProduct(11,-1);assert.equal(m.cartTotal,money(0));assert.equal(m.saveBlocked,false);
console.log("PASS 043: click event ignored, invoice ID and errors, visit history route, reward excess/paid/partial and confirmation, noncash gift payload, category preselection, search/cart/zero price.");
}finally{m.willDestroy();}
