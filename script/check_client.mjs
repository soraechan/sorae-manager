import assert from "node:assert/strict";
import { money, localDate, duration, minutesLeft, seatRows, activeCatalog, makeRequest } from "../assets/javascripts/discourse/lib/manager-format.js";

const now=Date.parse("2026-12-24T06:00:00Z");
const data={profile:{seat_count:45,warning_minutes:15},visits:[
  {seat:1,ends_at:"2026-12-24T07:00:00Z"},
  {seat:2,ends_at:"2026-12-24T06:10:00Z"},
  {seat:3,ends_at:"2026-12-24T05:50:00Z"}
],bookings:[{seat:4,arrival_at:"2026-12-24T07:00:00Z"}],categories:[{id:1,active:true},{id:2,active:false}],products:[{id:1,category_id:1,active:true},{id:2,category_id:1,active:false},{id:3,category_id:2,active:true}]};
assert.equal(seatRows(data,now).length,45);
assert.deepEqual(seatRows(data,now).slice(0,5).map(s=>s.state),["occupied","ending","late","reserved","free"]);
assert.equal(seatRows(data,now+3600000)[0].state,"late");
assert.equal(minutesLeft("2026-12-24T06:00:01Z",now),1);
assert.equal(localDate(new Date("2026-12-23T17:00:00Z")),"2026-12-24");
assert.equal(localDate(new Date("2026-12-23T16:59:59Z")),"2026-12-23");
assert.deepEqual(activeCatalog(data).map(p=>p.id),[1]);
assert.equal(money(425000),"425,000đ");
const payload={visit_id:12,product_id:1,quantity:2};
const req=makeRequest("add_service",payload,3,"key");
assert.deepEqual(JSON.parse(req.payload),payload);
assert.equal(req.revision,3);
assert.equal(req.request_key,"key");
assert.equal(duration(300),"5h");
assert.equal(duration(270),"4h 30p");
assert.equal(duration(125),"2h 05p");
assert.equal(duration(15),"15p");
assert.equal(seatRows(data,now)[2].time,"+10p");
console.log("PASS: 16 client assertions (seats, time zone, catalog visibility, money, request serialization)");
