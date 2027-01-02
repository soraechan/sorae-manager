const assert=require("node:assert/strict"),fs=require("node:fs");
const path=require("node:path"),{pathToFileURL}=require("node:url");
(async()=>{
const src=fs.readFileSync(path.join(__dirname,"../assets/javascripts/discourse/components/sorae-manager.gjs"),"utf8");
const lib=fs.readFileSync(path.join(__dirname,"../assets/javascripts/discourse/lib/manager-format.js"),"utf8");
const {billingAmount,billingTotal,money}=await import("data:text/javascript;base64,"+Buffer.from(lib).toString("base64"));
assert.equal(billingTotal(0,"300000"),300000);
assert.equal(billingTotal("100000","200000.0"),300000);
assert.equal(billingTotal(0,0),0);
for(const x of [null,undefined,"",NaN,"NaN",false,"300,000",Infinity]) assert.equal(billingTotal(x,300000),null);
const getter=src.split("\n").find(l=>l.startsWith("  get billSummary("));
const C=new Function("billingAmount","billingTotal","money","return class{"+getter+"}")(billingAmount,billingTotal,money);
const c=new C();c.billBoard={active_due:"0",debt:"300000",manual_debt:30};assert.equal(c.billSummary[2].value,"300,000đ");
c.billBoard={active_due:null,debt:300000};assert.equal(c.billSummary[2].value,"Chưa xác định");
assert(!src.includes('title="Đang tham gia giải">🏆'));
assert(src.includes('data-zero={{if t.count "false" "true"}}'));
assert(src.includes('this.visit.session_ca'));
console.log("PASS 0433: numeric/string billing totals, invalid values, no repeated cup, compact counters and ca labels.");
})().catch(e=>{console.error(e);process.exitCode=1});
