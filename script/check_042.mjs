import assert from "node:assert/strict";
import fs from "node:fs";
import {billingAmount,billingTotal,billingMoney,money,localDate,stamp,clock,duration,seatRows,activeCatalog,formField as field,makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component{constructor(args){this.args=args;}willDestroy(){}}
const ajaxCalls=[];
const ajax=async (url,opts)=>{ajaxCalls.push([url,opts]);return {revision:7,active_due:340000,debt:280000,manual_debt:5000,total:4,page:1,rows:rows};};
const Manager=new Function("Component","billingAmount","billingTotal","billingMoney","money","localDate","stamp","clock","duration","seatRows","activeCatalog","field","makeRequest","ajax",js)(Component,billingAmount,billingTotal,billingMoney,money,localDate,stamp,clock,duration,seatRows,activeCatalog,field,makeRequest,ajax);
globalThis.window={confirm:()=>true,matchMedia:()=>({matches:false})};globalThis.requestAnimationFrame=()=>0;
globalThis.document={hidden:false};
const rows=[
{id:11,seat:1,status:"open",balance:0,paid_amount:250000,subtotal:250000,discount:0,award_credit:0,deposit_credit:0,fish_credit:0,debt_waiver:0,started_at:"2026-12-24T08:00:00Z",ends_at:"2026-12-24T11:00:00Z"},
{id:12,seat:2,status:"open",balance:340000,paid_amount:0,subtotal:340000,discount:0,award_credit:0,deposit_credit:0,fish_credit:0,debt_waiver:0,started_at:"2026-12-24T10:00:00Z",ends_at:"2026-12-24T14:00:00Z",guest_name:"Anh A"},
{id:13,seat:3,status:"released",balance:280000,paid_amount:20000,subtotal:300000,discount:0,award_credit:0,deposit_credit:0,fish_credit:0,debt_waiver:0,started_at:"2026-12-23T08:00:00Z",closed_at:"2026-12-23T12:00:00Z",guest_name:"Anh B"},
{id:14,seat:3,status:"open",balance:0,paid_amount:100000,subtotal:100000,discount:0,award_credit:0,deposit_credit:0,fish_credit:0,debt_waiver:0,started_at:"2026-12-24T08:00:00Z",ends_at:"2026-12-24T15:00:00Z",tournament_active:true},
];
const m=new Manager({model:{ponds:[]}});
try{
m.now=Date.parse("2026-12-24T12:00:00Z");m.pondId="1";
m.data={pond:{id:1},profile:{seat_count:6,warning_minutes:15,revision:7},visits:[rows[0],rows[1],rows[3],{...rows[1],id:16,seat:4},{...rows[0],id:17,seat:5,balance:10000}],bookings:[{id:1,seat:6}],calendar_bookings:[],protected_seats:[4],live_events:[],customers:[],plans:[],products:[],categories:[]};
m.openForm("batch_release");
assert.deepEqual(m.bulkCandidates.map(v=>v.id),[11,12,14,17]);
assert.equal(m.bulkSeatRows.length,6);
assert.ok(m.bulkSeatRows.filter(x=>x.blocked).every(x=>[4,6].includes(x.number)));
m.bulkSelect("paid");assert.deepEqual(m.bulkIds,[11]);
m.bulkSelect("expired");assert.deepEqual(m.bulkIds,[11,17]);
m.bulkSelect("all");assert.deepEqual(m.bulkIds,[11,12,14,17]);assert.equal(m.bulkDebt,money(350000));assert.equal(m.bulkUnpaidCount,2);
assert.equal(m.bulkBlocked,true);
m.draft={...m.draft,confirm_release:true,confirm_unpaid:true};assert.equal(m.bulkBlocked,false);
m.bulkToggle(12);assert.equal(m.bulkBlocked,true);assert.equal(m.draft.confirm_unpaid,false);
m.bulkSelect("clear");assert.deepEqual(m.bulkIds,[]);
m.data.visits[2].tournament_id=51;
m.data.protected_seat_events={3:[51],4:[52]};
assert.ok(m.bulkCandidates.some(v=>v.id===14));
m.data.protected_seat_events[3]=[51,52];assert.ok(!m.bulkCandidates.some(v=>v.id===14));
m.data.protected_seat_events[3]=[51];m.data.extension={owner:false};assert.ok(!m.bulkCandidates.some(v=>v.id===14));m.data.extension={owner:true};

m.reset();m.selected=2;m.openForm("release_unpaid");assert.equal(m.draft.visit_id,12);assert.equal(m.draft.confirm_unpaid,false);
m.reset();
await m.syncBillBoard();assert.equal(ajaxCalls[0][0],"/quan-ly-ho-cau/ponds/1/billing.json");
assert.equal(m.billSummary[2].value,money(620000));assert.equal(m.manualDebtLabel,money(5000));
m.billSelect(true);assert.deepEqual(m.billIds,[12,13]);assert.equal(m.billChosenTotal,money(620000));
m.openBillPay();assert.equal(m.form.op,"batch_pay");assert.equal(m.draft.payer_visit_id,"");assert.equal(m.payTotal,620000);assert.equal(m.payInvalid,false);
m.changePayAmount(13,{target:{value:"80000"}});assert.equal(m.payTotal,420000);assert.equal(m.payRemainingLabel,money(200000));
m.changePayAmount(12,{target:{value:"340001"}});assert.equal(m.payInvalid,true);
m.changePayAmount(12,{target:{value:"1.5"}});assert.equal(m.payInvalid,true);
m.changePayAmount(12,{target:{value:"0"}});m.changePayAmount(13,{target:{value:"0"}});assert.equal(m.payInvalid,true);
m.payAll();assert.equal(m.payInvalid,false);
m.changePayAmount(13,{target:{value:"80000"}});m.changeField("payer_visit_id",{target:{value:"12",type:"select-one"}});
m.sendPending=async()=>{};await m.save({preventDefault(){}});
const cmd=m.pending;const payload=JSON.parse(cmd.payload);
assert.equal(cmd.operation,"batch_pay");assert.equal(cmd.revision,7);assert.deepEqual(payload.items,[{visit_id:12,amount:"340000",expected_balance:340000},{visit_id:13,amount:"80000",expected_balance:280000}]);assert.equal(payload.payer_visit_id,"12");assert.equal(payload.payment_method,"cash");
m.pending=null;m.reset();
m.data.profile.revision=8;assert.equal(m.billPayBlocked,true);
m.business={services:[{name:"A",quantity:0},{name:"B",quantity:0}],seats:[{seat:1,count:10},{seat:2,count:5}]};
assert.deepEqual(m.businessServiceBars.map(r=>r.bar),[0,0]);assert.deepEqual(m.businessSeatBars.map(r=>r.bar),[100,50]);assert.deepEqual(m.business.seats.map(r=>r.count),[10,5]);
// The history modal became shared (including embedded mode) before v0.4.19.
assert.match(source,/\{\{#if this\.historyOpen\}\}[\s\S]*?<section class="sm-panel sm-history-dialog"/);
assert.match(source,/\{\{#unless this\.embedded\}\}<section class="sm-panel sm-billing sm0410-billing"/);
assert.match(source,/class="sm-end-actions"/);
console.log("PASS 042: bulk eligibility/confirmation, stable invoice identity, partial/group collection, default unnamed payer, stale board, zero-safe bars, standalone markup.");
}finally{m.willDestroy();}
