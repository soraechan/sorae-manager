import assert from "node:assert/strict";
import fs from "node:fs";
import {money,localDate,stamp,duration,seatRows,activeCatalog,formField as field,makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component {constructor(args){this.args=args;} willDestroy(){}}
const Manager=new Function("Component","money","localDate","stamp","duration","seatRows","activeCatalog","field","makeRequest",js)(Component,money,localDate,stamp,duration,seatRows,activeCatalog,field,makeRequest);
globalThis.window={confirm:()=>true};globalThis.requestAnimationFrame=()=>0;
const m=new Manager({model:{ponds:[]}});
try{
m.now=Date.parse("2026-12-24T12:00:00Z");
m.data={pond:{id:1,name:"Hồ A",address:"Hà Nội"},profile:{seat_count:4,warning_minutes:15,revision:1},categories:[],products:[],plans:[{id:1,name:"Ca",minutes:360,price:250000,active:true}],customers:[{id:1,name:"Anh Cường",phone:"0900",active:true,debt:50000},{id:2,name:"Anh An",active:true,debt:0}],visits:[{id:11,seat:1,ends_at:"2026-12-24T11:00:00Z",balance:0,subtotal:250000,paid_amount:70000,award_credit:20000,deposit_credit:100000,fish_credit:60000},{id:12,seat:2,ends_at:"2026-12-24T11:00:00Z",balance:10000,tournament_active:true},{id:13,seat:3,ends_at:"2026-12-24T14:00:00Z",balance:0}],bookings:[],calendar_bookings:[{id:5,seat:4,arrival_at:"2026-12-24T14:00:00Z",ends_at:"2026-12-24T20:00:00Z",deposit_amount:20000}],fish_types:[{id:5,name:"Chép",buy_price:30000,retail_price:50000,wholesale_price:40000,buy_active:true,stock_grams:10000,stock_cost:300000}],summary:{paid:0,unpaid:60000,occupied:3},live_events:[]};
// 0.4.2 intentionally allows ordinary active seats; linked ones remain protected.
assert.deepEqual(m.bulkCandidates.map(r=>r.id),[11,13]);
m.openForm("batch_release");m.bulkSelect("paid");assert.deepEqual(m.bulkIds,[11]);
m.reset();m.debtOnly=true;assert.equal(m.customers.length,1);
m.selected=4;m.openForm("receive");m.chooseGuest(m.data.customers[0]);assert.equal(m.receiveDebt,true);m.clearGuest();assert.equal(m.receiveDebt,false);
m.reset();m.selected=1;m.openForm("checkout");assert.equal(m.checkoutTotal,money(0));
m.reset();m.openFish("sell",true);assert.equal(m.fishRows[0].price,50000);
const id=m.fishRows[0].key;
m.fishField(id,"kg",{target:{value:"2.125"}});assert.equal(m.fishComputed,106250);
m.changeField("mode",{target:{value:"wholesale"}});assert.equal(m.fishRows[0].price,40000);assert.equal(m.fishComputed,85000);assert.equal(m.fishRows[0].key,id);
m.changeField("final_total",{target:{value:"80000"}});assert.equal(m.fishTotalLabel,money(80000));
m.reset();m.calendarAction("receive",m.calendarRows[0]);assert.equal(m.draft.booking_id,5);assert.equal(m.selected,4);
m.reset();m.data.profile.archived_at="2026-12-24";m.openForm("save_customer");assert.equal(m.form,null);m.openForm("restore_pond");assert.equal(m.form.op,"restore_pond");
console.log("PASS 041: new client logic checks (bulk protection, debt reminders, deposit/offset subtotal, fish price snapshots and adjusted totals, calendar selection, archived guard).");
} finally {m.willDestroy();}
