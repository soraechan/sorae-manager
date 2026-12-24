/*
 * Regression check for SORAE MANAGER 0.1.1.
 * Executes the real component's data/field logic without Ember decorators or
 * template compiler; verifies the actual template keys that Glimmer uses.
 * For real DOM focus/IME behavior run the rendering test in Discourse staging.
 */
import assert from "node:assert/strict";
import fs from "node:fs";
import {money, localDate, stamp, duration, seatRows, activeCatalog, formField as field, makeRequest} from "../assets/javascripts/discourse/lib/manager-format.js";

const source=fs.readFileSync(new URL("../assets/javascripts/discourse/components/sorae-manager.gjs",import.meta.url),"utf8");
assert.match(source,/\{\{#each this\.fields key="key" as \|f\|\}\}/,"Field loop must use stable form+field keys; otherwise every keystroke replaces focused DOM");
assert.match(source,/\{\{#each f\.options key="value" as \|o\|\}\}/,"Same option must keep its DOM identity");
for(const match of source.matchAll(/\{\{#each\s+[^}]+\}\}/g)){
  assert.match(match[0],/\bkey="[^"]+"/,"Unkeyed list: "+match[0]);
}

const js=source.replace(/^import .*;\s*$/gm,"")
  .replace(/<template>[\s\S]*<\/template>/,"")
  .replace(/@(tracked|action)\s+/g,"")
  .replace("export default class","return class");
class Component { constructor(args){this.args=args;} willDestroy(){} }
const Manager=new Function("Component","money","localDate","stamp","duration","seatRows","activeCatalog","field","makeRequest",js)(Component,money,localDate,stamp,duration,seatRows,activeCatalog,field,makeRequest);
globalThis.window={confirm:()=>true};
globalThis.requestAnimationFrame=()=>0;
const m=new Manager({model:{ponds:[]}});
const teardown=()=>m.willDestroy();
m.data={pond:{id:1},profile:{seat_count:45,warning_minutes:15,revision:1},
  categories:[{id:1,name:"Đồ ăn",active:true},{id:2,name:"Nước",active:true}],
  products:[{id:1,category_id:1,name:"Cơm rang",unit:"Suất",price:30000,active:true},{id:2,category_id:2,name:"Trà",unit:"Cốc",price:10000,active:true}],
  plans:[{id:1,name:"Ca",minutes:360,price:200000,active:true}],
  customers:[{id:1,name:"Nguyễn Văn An",phone:"0900000000",active:true},{id:2,name:"Bình",active:true}],
  visits:[{id:3,seat:1,started_at:"2026-12-24T00:00:00Z",ends_at:"2027-01-01T00:00:00Z",subtotal:300000,balance:300000,paid_amount:0,lines:[],catches:[]}],
  bookings:[], summary:{paid:0,unpaid:300000,occupied:1},integration_available:true,full_integration_available:true,live_events:[{id:4,mode:"live",capacity:45,status:"open",ends_at:"2027-01-01T00:00:00Z",title:"Giải mẫu"}]};
const ops=["new_pond","configure","save_category","save_product","save_plan","save_customer","book","move_booking","cancel_booking","receive","extend","edit_session","add_service","void_line","move","record_catch","void_catch","checkout","pay","release","link_tournament","link_history","cancel_visit","add_expense","void_expense","save_program_finance","add_income","void_income"];
let checked=0;
try {
  for(const op of ops){
    m.reset();m.openForm(op,{id:1});
    const start=m.fields;
    assert.ok(start.length,op+" renders fields");
    const keys=start.map(f=>f.key);
    assert.equal(new Set(keys).size,keys.length,op+" has unique field keys");
    for(const f of start){
      assert.notEqual(f.key,undefined,op+" has persistent key");
      assert.equal(m.fields.find(x=>x.name===f.name).key,f.key);
      if(f.isCheckbox){
        m.changeField(f.name,{target:{type:"checkbox",checked:false}});
        assert.equal(m.fields.find(x=>x.name===f.name).value,false);
        m.changeField(f.name,{target:{type:"checkbox",checked:true}});
        assert.equal(m.fields.find(x=>x.name===f.name).value,true);
      } else if(f.isSelect){
        for(const option of f.options){
          m.changeField(f.name,{target:{type:"select-one",value:option.value}});
          assert.equal(String(m.draft[f.name]),option.value);
          assert.equal(m.fields.find(x=>x.name===f.name).options.find(x=>x.value===option.value)?.selected,true);
        }
      } else {
        const values=f.type==="number"?["1","12","123","12",""]:f.type==="datetime-local"?["2026-12-24T07:00","2026-12-24T08:30"]:f.type==="tel"?["0","09","0987","098"]:["N","Ng","Ngu","Nguy","Nguyễn","Nguyễn Văn","Nguyễn Văn An","Nguyễn Văn Ánh","", "Đồ ăn\nNước uống"];
        for(const value of values){
          const before=m.fields;
          m.changeField(f.name,{target:{type:f.type,value}});
          const after=m.fields;
          assert.equal(m.draft[f.name],value,op+" draft retains all typed characters");
          assert.deepEqual(after.map(x=>x.key),before.map(x=>x.key),op+" keys stable after each input/IME intermediate value");
          assert.equal(after.find(x=>x.name===f.name).value,value);
        }
      }
      m.now+=15000;
      assert.deepEqual(m.fields.map(x=>x.key),keys,op+" keys stable during clock tick");
      checked++;
    }
    m.openForm(op,{id:1});
    assert.ok(m.fields.every(x=>!keys.includes(x.key)),op+" deliberate new form has fresh identity");
  }
  m.reset();m.openForm("add_service",{id:1});
  const fieldKey=m.fields.find(x=>x.name==="product_id").key;
  m.searchPicker({target:{value:"Trà"}});
  assert.equal(m.fields.find(x=>x.name==="product_id").key,fieldKey);
  assert.deepEqual(new Set(m.fields.find(x=>x.name==="product_id").options.map(o=>o.value)),new Set(["1","2"]),"Selected product retained during filter");
  console.log("PASS: "+ops.length+" forms, "+checked+" fields, stable key/option identity, drafts, search and timer; no actual Ember DOM rendering.");
} finally {teardown();}
