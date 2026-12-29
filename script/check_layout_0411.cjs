// Browser fixture using the actual stylesheet (not the Ember runtime).
const { chromium }=require("playwright");
const fs=require("node:fs"), assert=require("node:assert/strict");
const css=fs.readFileSync(require("node:path").join(__dirname,"../assets/stylesheets/sorae-manager.scss"),"utf8");
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||"/usr/bin/chromium",args:["--no-sandbox"]});
 try{
 const page=await browser.newPage();let checks=0;
 for(const width of [320,390,768,1280])for(const dark of [false,true]){
  await page.setViewportSize({width,height:740});
  const header='<style>:root{--primary:'+(dark?'#f0f0f0':'#222')+';--secondary:'+(dark?'#191919':'#fff')+';--primary-low:'+(dark?'#3b3b3b':'#ddd')+';--primary-low-mid:#888;--primary-medium:'+(dark?'#bdbdbd':'#565656')+';--primary-very-low:'+(dark?'#272727':'#f7f7f7')+';--tertiary:#3985b0;--danger:#da5555;--header-offset:60px}*{box-sizing:border-box}body{margin:0 8px;background:var(--secondary);font:16px Arial,sans-serif}.btn{display:inline-flex;align-items:center;justify-content:center;border:0;padding:.5rem .65rem}'+css+'</style>';
  const invoice='<div class="sm0411-pay-row"><div><strong>Ô 7 · Nguyễn Văn Cường</strong><small>#43 · Còn thu 250,000đ</small></div><label>Số tiền thu (đ)<input inputmode="numeric" value="250,000"></label><small class="sm0411-pay-rest">Còn lại 0đ</small></div>';
  await page.setContent(header+'<div class="sm-shell"><form class="sm-panel sm-form sm-pay-form sm0411-compact"><div class="sm-title"><h2>Thanh toán hóa đơn</h2><button class="btn">Đóng</button></div><fieldset><div class="sm-wide sm0411-pay-list"><div class="sm0411-pay-head"><strong>15 hóa đơn</strong><button class="btn">✓ Thu đủ tất cả</button></div>'+invoice.repeat(15)+'</div></fieldset><button class="btn btn-primary sm-full" type="submit">Xác nhận thu 3,750,000đ</button></form></div>');
  let d=await page.evaluate(()=>{const f=document.querySelector("form"),body=f.querySelector("fieldset"),button=f.querySelector("[type=submit]"),r=f.getBoundingClientRect(),b=button.getBoundingClientRect(),row=f.querySelector(".sm0411-pay-row"),inp=row.querySelector("input").getBoundingClientRect();return {width:innerWidth,scroll:document.documentElement.scrollWidth,modal:r.toJSON(),button:b.toJSON(),scrollable:body.scrollHeight>body.clientHeight,rowRight:row.getBoundingClientRect().right,inputRight:inp.right};});
  assert.ok(d.scroll<=width);assert.ok(d.modal.left>=-1&&d.modal.right<=width+1);assert.ok(d.button.bottom<=740+1);assert.ok(d.scrollable);assert.ok(d.inputRight<=d.rowRight+1);
  await page.setContent(header+'<div class="sm-shell"><section class="sm-panel"><details class="sm-config-group sm0411-catalog-group sm-tone-purple" open><summary><span>🐟 Trắm đen bảo tồn</span><small>3 loại · 12 khuyên</small></summary><div class="sm0411-catalog-actions"><button class="btn sm0411-subtle">＋ Loại cá</button><button class="btn sm0411-subtle">◇ Thêm khuyên</button><details class="sm0411-menu" open><summary>⋯</summary><div><button class="btn">Sửa tên nhóm</button><button class="btn">Xóa nhóm</button></div></details></div><div class="sm0411-fish-row"><div class="sm0411-line"><div><strong>Trắm đen Bú bình Hugo Bảo tồn</strong><small>Khối lượng (kg) · Đang dùng</small></div><details class="sm0411-menu"><summary>⋯</summary></details></div><div class="sm0411-line sm0411-rate"><div><small>Giá lật vợt</small><strong>250,000đ/con</strong></div></div></div></details></section></div>');
  d=await page.evaluate(()=>({scroll:document.documentElement.scrollWidth,menu:document.querySelector(".sm0411-menu > div").getBoundingClientRect().toJSON(),nameWidth:document.querySelector(".sm0411-line > div").getBoundingClientRect().width}));
  assert.ok(d.scroll<=width);assert.ok(d.menu.left>=0&&d.menu.right<=width);assert.ok(d.nameWidth>100);checks++;
 }
 console.log("PASS 0411 layout fixture: "+checks+" viewport/theme combinations, compact invoice scrolling, visible confirmation and catalog menu bounds.");
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
