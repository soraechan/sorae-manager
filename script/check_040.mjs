import assert from "node:assert/strict";
import fs from "node:fs";
import * as fmt from "../assets/javascripts/discourse/lib/manager-format.js";
const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
const js=source.replace(/^import .*;\s*$/gm,"").replace(/<template>[\s\S]*<\/template>/,"").replace(/@(tracked|action)\s+/g,"").replace("export default class","return class");
class Component {constructor(args){this.args=args;} willDestroy(){}}
const m=new Function("Component","money","localDate","stamp","duration","seatRows","activeCatalog","field","makeRequest","clock",js)(Component,fmt.money,fmt.localDate,fmt.stamp,fmt.duration,fmt.seatRows,fmt.activeCatalog,fmt.formField,fmt.makeRequest,fmt.clock);
globalThis.window={confirm:()=>true};globalThis.requestAnimationFrame=()=>0;
const x=new m({model:{ponds:[]}});
try{
 x.data={pond:{id:1},profile:{seat_count:45,revision:1,warning_minutes:15},plans:[{id:1,name:"Ca 5h",minutes:300,price:250000,active:true},{id:2,name:"Ca 10h",minutes:600,price:350000,active:true}],customers:[{id:1,name:"Anh Cường",phone:"0900000001",active:true},{id:2,name:"Anh Tuấn",phone:"0900000002",active:true}],categories:[{id:1,name:"Nước",active:true},{id:2,name:"Đồ ăn",active:true},{id:3,name:"Ngừng",active:false}],products:[{id:1,name:"Trà",category_id:1,price:10000,active:true},{id:2,name:"Mì",category_id:2,price:35000,active:true},{id:3,name:"Ẩn",category_id:3,price:5000,active:true}],visits:[{id:7,seat:1,started_at:"2026-12-24T07:00:00Z",ends_at:"2026-12-24T12:00:00Z",lines:[],catches:[]}],bookings:[],live_events:[],summary:{},integration_available:true};
 x.openForm("receive");x.draft={...x.draft,guest_name:"cuong",start_day:"2026-12-24",start_hour:"22",start_minute:"45",plan_id:"1"};
 assert.equal(x.guestSuggestions[0].id,1);
 x.chooseGuest(x.guestSuggestions[0]);assert.equal(x.draft.guest_phone,"0900000001");
 assert.equal(x.endValue,"2026-12-25T03:45");x.toggleEnd();assert.equal(x.endValue,"2026-12-25T03:45");
 x.openForm("add_services");assert.equal(x.serviceProducts.length,2);x.adjustProduct(1,2);x.setGroup("2");x.adjustProduct(2,1);assert.equal(x.cartItems.length,2);assert.equal(x.cartTotal,"55.000đ");x.setGroup("1");assert.equal(x.serviceProducts[0].quantity,2);assert.equal(x.cartItems.length,2);
 assert.match(source,/case "edit_guest"/);assert.match(source,/fee_mode:"base"/);assert.match(source,/shared/);assert.match(source,/key="id"/);
 console.log("PASS 040: accent-insensitive customer lookup, phone autofill, 24h midnight rollover, actual catalog prices, multi-category cart, inactive item exclusion.");
}finally{x.willDestroy();}
