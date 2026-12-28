// Isolated browser layout fixture: actual plugin CSS, representative markup, not Ember runtime.
const {chromium}=require("playwright");
const fs=require("node:fs"),assert=require("node:assert/strict");
const css=fs.readFileSync(require("node:path").join(__dirname,"../assets/stylesheets/sorae-manager.scss"),"utf8");
(async()=>{
 const browser=await chromium.launch({...(process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:{}),args:["--no-sandbox"]});
 try {
  const page=await browser.newPage();
  let count=0;
  for(const width of [320,390,768,1280])for(const dark of [false,true]){
   await page.setViewportSize({width,height:900});
   await page.setContent('<style>:root{--primary:'+(dark?'#f0f0f0':'#222')+';--secondary:'+(dark?'#191919':'#fff')+';--primary-low:'+(dark?'#3b3b3b':'#ddd')+';--primary-low-mid:#888;--primary-medium:'+(dark?'#bdbdbd':'#565656')+';--primary-very-low:'+(dark?'#272727':'#f7f7f7')+';--tertiary:#3985b0}*{box-sizing:border-box}body{margin:0 8px;background:var(--secondary);font:16px Arial,sans-serif}.btn{display:inline-flex;align-items:center;justify-content:center;border:0;padding:.5rem .65rem}.btn:disabled{opacity:.5}'+css+'</style>'+
   '<section class="sm-shell"><header class="sm-header sm-header-v046"><div class="sm-header-main"><div class="sm-brand">SORAE MANAGER</div><label class="sm-header-pond"><select><option>Hồ câu thử nghiệm với tên tương đối dài</option></select></label></div><div class="sm-header-tools"><a class="sm-live-link">SORAE TRỰC TIẾP ↗</a><button class="btn sm-header-more">⋯</button></div></header>'+
   '<nav class="sm-nav sm-nav-v045 sm-nav-v046">'+["Điều hành","Dịch vụ","Khách quen","Thu chi","Đối soát","Thiết lập","Giải đấu","Quản lý cá","Thống kê","Theo dõi cá"].map((v,i)=>'<button class="btn sm-nav-teal '+(i===0?'sm-active':'')+'">◉ '+v+'</button>').join("")+'</nav>'+
   '<section class="sm-panel sm-customer-panel"><div class="sm-row sm-customer sm-customer-v046"><div class="sm-customer-info"><strong>Nguyễn Văn Cường</strong><small>0987654321 <span class="sm-tier">VIP</span></small><small>12 lượt · 320.000đ · 28/12/2026</small><strong class="sm-due">Còn nợ 350.000đ</strong></div><div class="sm-customer-actions sm-has-debt">'+["Thu nợ","Chỉnh nợ","Lịch sử","Sửa"].map(v=>'<button class="btn">'+v+'</button>').join("")+'</div></div></section>'+
   '<section class="sm-panel sm-settings-v045"><div class="sm-layout-v046"><div class="sm-layout-row sm-layout-blue"><span class="sm-layout-drag">⠿</span><span class="sm-layout-number">10</span><span class="sm-layout-icon">🐟</span><div class="sm-layout-name"><strong>Quản lý cá</strong><small>Nghiệp vụ đang tắt</small></div><button class="btn sm-layout-switch">Ẩn</button><div class="sm-layout-arrows"><button class="btn">↑</button><button class="btn">↓</button></div></div></div></section></section>');
   const data=await page.evaluate(()=>{
    const rect=s=>document.querySelector(s).getBoundingClientRect();
    const nav=[...document.querySelectorAll(".sm-nav .btn")].map(b=>({w:b.getBoundingClientRect().width,top:b.getBoundingClientRect().top,flex:getComputedStyle(b).flexGrow}));
    return {scroll:document.documentElement.scrollWidth,viewport:innerWidth,info:rect(".sm-customer-info").width,infoBottom:rect(".sm-customer-info").bottom,actionsTop:rect(".sm-customer-actions").top,nav,arrows:rect(".sm-layout-arrows").right,layout:rect(".sm-layout-row").right,header:rect(".sm-header").right,tools:rect(".sm-header-tools").right};
   });
   assert.ok(data.scroll<=width,JSON.stringify({width,dark,data}));assert.ok(data.nav.every(x=>x.flex==="0"));
   assert.ok(data.arrows<=data.layout+1);assert.ok(data.tools<=data.header+1);
   if(width<=760){assert.ok(data.info>200);assert.ok(data.actionsTop>=data.infoBottom);}
   count++;
  }
  console.log("PASS 046 browser fixture: "+count+" combinations (320/390/768/1280 px × light/dark), no viewport overflow, nav non-stretch, customer info/actions responsive, layout arrows and header in bounds; not live Ember.");
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1)});
