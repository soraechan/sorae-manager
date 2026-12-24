import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { on } from "@ember/modifier";
import { fn } from "@ember/helper";
import { ajax } from "discourse/lib/ajax";
import { money, localDate, stamp, seatRows, activeCatalog, formField as field, makeRequest } from "../lib/manager-format";

const BASE="/quan-ly-ho-cau";
const tabs=[["seats","Điều hành"],["services","Dịch vụ"],["customers","Khách quen"],["reports","Thu chi"],["settings","Thiết lập"],["live","Giải đấu"]];
const payments=[{value:"cash",label:"Tiền mặt"},{value:"transfer",label:"Chuyển khoản"},{value:"other",label:"Khác"}];
const operationNames={configure:"Thiết lập hồ",save_category:"Lưu nhóm dịch vụ",save_product:"Lưu dịch vụ",save_plan:"Lưu ca câu",save_customer:"Lưu khách quen",book:"Đặt ô",cancel_booking:"Hủy đặt ô",receive:"Nhận ô",extend:"Nối ca",add_service:"Thêm dịch vụ",void_line:"Hủy dòng dịch vụ",move:"Đổi ô",record_catch:"Báo cá / cân cá",void_catch:"Hủy báo cá",checkout:"Thanh toán và trả ô",cancel_visit:"Hủy lượt câu",add_expense:"Ghi chi phí",void_expense:"Hủy chi phí",new_pond:"Tạo hồ câu"};
const choice=(value,label)=>({value:String(value),label});
const normalize=s=>String(s||"").toLocaleLowerCase("vi-VN").normalize("NFD").replace(/[\u0300-\u036f]/g,"").replace(/đ/g,"d");
const matches=(q,...values)=>normalize(values.join(" ")).includes(normalize(q));
const newKey=()=>{
  if(globalThis.crypto.randomUUID)return globalThis.crypto.randomUUID();
  const bytes=globalThis.crypto.getRandomValues(new Uint8Array(16));
  bytes[6]=(bytes[6]&15)|64;bytes[8]=(bytes[8]&63)|128;
  const hex=Array.from(bytes,b=>b.toString(16).padStart(2,"0")).join("");
  return [hex.slice(0,8),hex.slice(8,12),hex.slice(12,16),hex.slice(16,20),hex.slice(20)].join("-");
};

export default class SoraeManager extends Component {
  @tracked ponds=[];
  @tracked data=null;
  @tracked pondId="";
  @tracked tab="seats";
  @tracked selected=1;
  @tracked form=null;
  // New identity only when the user opens a form, never while typing.
  formSequence=0;
  @tracked draft={};
  @tracked error="";
  @tracked notice="";
  @tracked busy=false;
  @tracked pending=null;
  @tracked now=Date.now();
  clockOffset=0;
  @tracked query="";
  @tracked customerQuery="";
  @tracked day=localDate();
  @tracked report=null;
  @tracked receiptId=null;
  @tracked pickerQuery="";
  @tracked history=null;

  constructor() {
    super(...arguments);
    this.ponds=this.args.model?.ponds||[];
    this.timer=setInterval(()=>{this.now=Date.now()+this.clockOffset;},15000);
  }
  willDestroy(){super.willDestroy();clearInterval(this.timer);}
  get locked(){return this.busy||!!this.pending;}
  get profile(){return this.data?.profile;}
  get path(){return BASE+"/ponds/"+encodeURIComponent(this.pondId);}
  get nav(){return tabs.map(([value,label])=>({value,label,active:this.tab===value}));}
  get pondOptions(){return this.ponds.map(p=>({...p,selected:String(p.id)===String(this.pondId)}));}
  get seats(){return this.profile?seatRows(this.data,this.now).map(r=>({...r,selected:this.selected===r.number,css:"sm-seat sm-"+r.state+(this.selected===r.number?" sm-selected":"")})):[];}
  get current(){return this.seats.find(s=>s.number===this.selected);}
  get visit(){return this.current?.visit;}
  get booking(){return this.current?.booking;}
  get activePlans(){return (this.data?.plans||[]).filter(p=>p.active);}
  get planChoices(){return this.activePlans.map(p=>choice(p.id,p.name+" · "+p.minutes+" phút · "+money(p.price)));}
  get customerChoices(){return [choice("","Khách lẻ / không nhập tên"),...(this.data?.customers||[]).filter(c=>c.active&&(matches(this.pickerQuery,c.name,c.phone)||String(c.id)===String(this.draft.customer_id))).map(c=>choice(c.id,c.name+(c.phone?" · "+c.phone:"")))];}
  get productChoices(){return activeCatalog(this.data).filter(p=>matches(this.pickerQuery,p.name)||String(p.id)===String(this.draft.product_id)).map(p=>choice(p.id,p.name+" · "+money(p.price)+"/"+p.unit));}
  get categoryChoices(){return this.data.categories.map(c=>choice(c.id,c.name+(c.active?"":" (Ngừng bán)")));}
  get catalog(){return this.data.categories.map(c=>({...c,products:this.data.products.filter(p=>p.category_id===c.id&&matches(this.query,p.name,c.name)).map(p=>({...p,priceLabel:money(p.price)}))}));}
  get customers(){return this.data.customers.filter(c=>matches(this.customerQuery,c.name,c.phone,c.tier)).map(c=>({...c,spentLabel:money(c.spent),lastLabel:stamp(c.last_visit)}));}
  get paid(){return money(this.data?.summary.paid);}
  get unpaid(){return money(this.data?.summary.unpaid);}
  get occupied(){return this.data?.summary.occupied||0;}
  get ending(){return this.seats.filter(s=>["late","ending"].includes(s.state)).length;}
  get bookingCount(){return this.data?.bookings.length||0;}
  get formTitle(){return this.form?operationNames[this.form.op]:"";}
  get showCheckout(){return this.form?.op==="checkout";}
  get checkoutTotal(){return money(Math.max(0,(this.visit?.subtotal||0)-Number(this.draft.discount||0)));}
  get selectedTotal(){return money(this.visit?.subtotal);}
  get fee(){return money(this.visit?.fee);}
  get service(){return money(this.visit?.service);}
  get selectedTime(){return this.visit?stamp(this.visit.started_at)+" – "+stamp(this.visit.ends_at):"";}
  get bookingTime(){return stamp(this.booking?.arrival_at);}
  get visibleLines(){return (this.visit?.lines||[]).map(l=>({...l,total:money(l.unit_price*l.quantity),unitLabel:money(l.unit_price),canVoid:l.kind==="service"&&!l.voided_at}));}
  get visibleCatches(){return (this.visit?.catches||[]).map(r=>({...r,label:r.quantity+" cá"+(r.grams?" · "+(r.grams/1000).toLocaleString("vi-VN")+" kg":" · chưa cân")}));}
  get orderReady(){return activeCatalog(this.data).length>0;}
  get showPicker(){return ["receive","book","add_service"].includes(this.form?.op)&&!(this.form?.op==="receive"&&this.booking);}
  get productPicker(){return this.form?.op==="add_service";}
  get receiveReady(){return this.activePlans.length>0;}
  get bookReady(){return !this.current?.visit&&!this.booking;}
  get moveChoices(){return this.seats.filter(s=>s.state==="free").map(s=>choice(s.number,"Ô "+s.number));}
  get activeEvents(){return (this.data?.live_events||[]).filter(t=>["running","settling"].includes(t.status));}
  get liveEvents(){return (this.data?.live_events||[]).map(t=>({...t,path:"/giai-dau/"+encodeURIComponent(t.public_slug),time:stamp(t.starts_at),stateLabel:({open:"Mở",closed:"Đã chốt",running:"Đang chạy",settling:"Chờ tổng kết",finished:"Đã kết thúc",cancelled:"Đã hủy"})[t.status]}));}
  get csvPath(){return this.path+"/report.csv?day="+encodeURIComponent(this.report?.summary.date||this.day);}
  get historyRows(){return (this.history?.visits||[]).map(v=>({...v,time:stamp(v.started_at),amountLabel:money(v.paid_amount),statusLabel:({open:"Đang câu",paid:"Đã thu",cancelled:"Đã hủy"})[v.status]}));}
  get historyPrev(){return (this.history?.page||1)>1;}
  get historyNext(){return this.history&&this.history.page*50<this.history.total;}
  get reportSummary(){
    if(!this.report)return [];
    const s=this.report.summary;
    return [["Đã thu",s.paid],["Tiền câu trước giảm",s.fee],["Dịch vụ trước giảm",s.service],["Giảm giá",s.discount],["Tiền mặt",s.cash],["Chuyển khoản",s.transfer],["Khác",s.other],["Chi phí đã ghi",s.expenses],["Thu trừ chi đã ghi",s.paid-s.expenses]].map(([label,v])=>({label,value:money(v)}));
  }
  get receipts(){return (this.report?.receipts||[]).map(v=>({...v,opened:this.receiptId===v.id,paidLabel:money(v.paid_amount),subtotalLabel:money(v.subtotal),discountLabel:money(v.discount),time:stamp(v.closed_at),cancelled:v.status==="cancelled",methodLabel:payments.find(p=>p.value===v.payment_method)?.label||"—",lineRows:v.lines.map(l=>({...l,total:money(l.unit_price*l.quantity)}))}));}
  get expenses(){return (this.report?.expenses||[]).map(r=>({...r,amountLabel:money(r.amount),time:stamp(r.spent_at)}));}
  get audit(){return (this.report?.audit||[]).map(r=>({...r,label:operationNames[r.operation]||r.operation,time:stamp(r.created_at),detail:Object.entries(r.details||{}).map(([k,v])=>k+": "+(v&&typeof v==="object"?JSON.stringify(v):String(v??""))).join(" · ")}));}
  get receiptPrev(){return (this.report?.page||1)>1;}
  get receiptNext(){return this.report&&this.report.page*50<this.report.total;}
  get expensePrev(){return (this.report?.expense_page||1)>1;}
  get expenseNext(){return this.report&&this.report.expense_page*50<this.report.expense_total;}
  get auditPrev(){return (this.report?.audit_page||1)>1;}
  get auditNext(){return this.report&&this.report.audit_page*50<this.report.audit_total;}
  get fields(){
    if(!this.form)return [];
    const f=this.form;
    let rows=[];
    const name=(label="Tên")=>field("name",label,"text",null,{required:true,max:120});
    const note=(label="Ghi chú", max=500)=>field("note",label,"textarea",null,{max});
    const number=(key,label,min,max)=>field(key,label,"number",null,{required:true,min,max});
    const select=(key,label,options)=>field(key,label,"select",options,{required:key!=="customer_id"});
    const active=field("active","Đang hoạt động","checkbox");
    const reason=field("reason","Lý do","text",null,{required:true,max:250});
    switch(f.op){
      case "new_pond":rows=[field("name","Tên hồ câu","text",null,{required:true,max:140}),field("address","Địa chỉ","text",null,{required:true,max:250})];break;
      case "configure":rows=[number("seat_count","Số ô",1,500),number("warning_minutes","Nhắc trước khi hết ca (phút)",1,180)];break;
      case "save_category":rows=[field("name","Tên nhóm dịch vụ","text",null,{required:true,max:80}),active];break;
      case "save_product":rows=[select("category_id","Danh mục",this.categoryChoices),name("Tên sản phẩm / dịch vụ"),field("unit","Đơn vị (lon, suất, gói...)","text",null,{required:true,max:40}),number("price","Giá bán (đ)",0,100000000),active];break;
      case "save_plan":rows=[field("name","Tên ca / gói nối ca","text",null,{required:true,max:100}),number("minutes","Thời lượng (phút)",1,1440),number("price","Giá (đ)",0,100000000),active];break;
      case "save_customer":rows=[name("Tên khách"),field("phone","Số điện thoại","tel",null,{max:40}),field("tier","Nhóm khách / hạng thành viên","text",null,{max:60}),note("Ghi chú",1000),active];break;
      case "book":rows=[select("customer_id","Khách quen",this.customerChoices),field("guest_name","Tên khách (nếu không chọn khách quen)","text",null,{max:120}),field("arrival_at","Giờ dự kiến đến (giờ VN)","datetime-local",null,{required:true}),note()];break;
      case "receive":rows=[select("plan_id","Chọn ca câu",this.planChoices),...(this.booking?[]:[select("customer_id","Khách quen",this.customerChoices),field("guest_name","Tên khách lẻ (không bắt buộc)","text",null,{max:120})]),note()];break;
      case "extend":rows=[select("plan_id","Chọn gói nối ca",this.planChoices)];break;
      case "add_service":rows=[select("product_id","Sản phẩm",this.productChoices),number("quantity","Số lượng",1,1000)];break;
      case "move":rows=[select("seat","Ô mới",this.moveChoices)];break;
      case "record_catch":rows=[number("quantity","Số cá",1,1000),field("grams","Trọng lượng (gram, bỏ trống nếu không cân)","number",null,{min:1,max:1000000}),field("species","Loài cá","text",null,{max:80}),note()];break;
      case "checkout":rows=[number("discount","Giảm giá (đ)",0,this.visit?.subtotal||0),select("payment_method","Hình thức",payments),note("Ghi chú thanh toán")];break;
      case "add_expense":rows=[name("Nội dung chi"),number("amount","Số tiền (đ)",1,1000000000),note()];break;
      default:rows=[reason];
    }
    return rows.map(r=>({...r,key:f.key+":"+r.name,value:this.draft[r.name]??"",isCheckbox:r.type==="checkbox",isSelect:r.type==="select",isTextarea:r.type==="textarea",options:(r.options||[]).map(o=>({...o,selected:String(this.draft[r.name]??"")===String(o.value)}))}));
  }

  setError(e){this.error=e?.jqXHR?.responseJSON?.errors?.join(" · ")||e?.responseJSON?.errors?.join(" · ")||e?.message||"Không thực hiện được. Kiểm tra kết nối và quyền truy cập.";}
  update(data){if(data.now){this.clockOffset=Date.parse(data.now)-Date.now();this.now=Date.now()+this.clockOffset;}this.data=data;this.pondId=String(data.pond.id);this.ponds=this.ponds.map(p=>p.id===data.pond.id?data.pond:p);if(this.profile&&this.selected>this.profile.seat_count)this.selected=1;}
  reset(){this.form=null;this.draft={};this.pickerQuery="";this.error="";this.notice="";}
  @action async choosePond(e){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?")){e.target.value=this.pondId;return;}
    this.reset();this.busy=true;this.data=null;this.report=null;this.history=null;this.pondId=e.target.value;this.tab="seats";this.selected=1;
    try{if(this.pondId)this.update(await ajax(this.path+".json"));}catch(e2){this.setError(e2);}finally{this.busy=false;}
  }
  @action async activate(){
    if(this.locked)return;
    this.busy=true;this.error="";
    try{this.update(await ajax(this.path+"/activate.json",{type:"POST"}));this.tab="settings";this.notice="Hồ đã được kích hoạt. Thiết lập số ô và các loại ca câu trước khi sử dụng.";}catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action async refresh(){
    if(this.busy)return;
    if((this.form||this.pending)&&!window.confirm("Tải lại trạng thái từ máy chủ? Nội dung chưa lưu sẽ bị bỏ. Kiểm tra lịch sử nếu thao tác vừa rồi chưa rõ kết quả."))return;
    this.pending=null;this.reset();this.history=null;this.busy=true;
    try{const index=await ajax(BASE+"/list.json");this.ponds=index.ponds;if(this.pondId){this.update(await ajax(this.path+".json"));if(this.tab==="reports")await this.fetchReport();}}catch(e){this.setError(e);this.data=null;}finally{this.busy=false;}
  }
  @action async changeTab(tab){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();this.tab=tab;this.history=null;
    if(tab==="reports"){this.busy=true;try{await this.fetchReport();}catch(e){this.setError(e);}finally{this.busy=false;}}
  }
  @action selectSeat(n){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();this.selected=n;
    if(window.matchMedia("(max-width: 760px)").matches) requestAnimationFrame(()=>document.querySelector(".sm-seat-detail")?.scrollIntoView({block:"nearest",behavior:"smooth"}));
  }
  @action async openHistory(id, page=1){
    if(this.locked)return;
    this.busy=true;this.error="";
    try{this.history=await ajax(this.path+"/customers/"+encodeURIComponent(id)+"/history.json",{data:{page}});}
    catch(e){this.history=null;this.setError(e);}finally{this.busy=false;}
  }
  @action closeHistory(){this.history=null;}
  @action async pageHistory(delta){if(this.history)await this.openHistory(this.history.customer.id,this.history.page+delta);}
  @action searchPicker(e){this.pickerQuery=e.target.value;}
  @action searchProducts(e){this.query=e.target.value;}
  @action searchCustomers(e){this.customerQuery=e.target.value;}
  @action changeDay(e){this.day=e.target.value;this.report=null;}
  @action async loadReport(){if(this.locked)return;this.busy=true;this.error="";try{await this.fetchReport();}catch(e){this.setError(e);}finally{this.busy=false;}}
  async fetchReport(page=1,expense_page=1,audit_page=1){
    this.report=await ajax(this.path+"/report.json",{data:{day:this.day,page,expense_page,audit_page}});this.receiptId=null;
  }
  @action async paginate(kind,delta){
    if(this.locked||!this.report)return;
    this.busy=true;this.error="";
    const r=this.report;
    try{await this.fetchReport(r.page+(kind==="receipt"?delta:0),r.expense_page+(kind==="expense"?delta:0),r.audit_page+(kind==="audit"?delta:0));}catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action toggleReceipt(id){this.receiptId=this.receiptId===id?null:id;}
  @action openForm(op,row=null){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();
    const current=this.visit, b=this.booking;
    const form={op,key:++this.formSequence};
    let d={};
    switch(op){
      case "new_pond":d={name:"",address:""};break;
      case "configure":d={seat_count:this.profile.seat_count,warning_minutes:this.profile.warning_minutes};break;
      case "save_category":d={id:row?.id,name:row?.name||"",active:row?.active??true};break;
      case "save_product":d={id:row?.id,category_id:row?.category_id||this.data.categories[0]?.id||"",name:row?.name||"",unit:row?.unit||"",price:row?.price??"",active:row?.active??true};break;
      case "save_plan":d={id:row?.id,name:row?.name||"",minutes:row?.minutes||360,price:row?.price??"",active:row?.active??true};break;
      case "save_customer":d={id:row?.id,name:row?.name||"",phone:row?.phone||"",tier:row?.tier||"",note:row?.note||"",active:row?.active??true};break;
      case "book":d={seat:this.selected,customer_id:"",guest_name:"",arrival_at:"",note:""};break;
      case "cancel_booking":d={booking_id:b?.id,reason:""};break;
      case "receive":d={seat:this.selected,booking_id:b?.id,plan_id:this.planChoices[0]?.value||"",customer_id:"",guest_name:"",note:""};break;
      case "extend":d={visit_id:current?.id,plan_id:this.planChoices[0]?.value||""};break;
      case "add_service":d={visit_id:current?.id,product_id:row?.id||this.productChoices[0]?.value||"",quantity:1};break;
      case "void_line":d={visit_id:current?.id,line_id:row.id,reason:""};break;
      case "move":d={visit_id:current?.id,seat:this.moveChoices[0]?.value||""};break;
      case "record_catch":d={visit_id:current?.id,quantity:1,grams:"",species:"",note:""};break;
      case "void_catch":d={visit_id:current?.id,catch_id:row.id,reason:""};break;
      case "checkout":d={visit_id:current?.id,expected_subtotal:current?.subtotal,discount:0,payment_method:"cash",note:""};break;
      case "cancel_visit":d={visit_id:current?.id,reason:""};break;
      case "add_expense":d={name:"",amount:"",note:""};break;
      case "void_expense":d={expense_id:row.id,reason:""};break;
      default:return;
    }
    this.draft=d;this.form=form;
    requestAnimationFrame(()=>document.querySelector(".sm-form")?.scrollIntoView({block:"start",behavior:"smooth"}));
  }
  @action changeField(key,e){
    // Keep the native input node/caret and do not invalidate tracked state for
    // unchanged input (composition and duplicate events can emit the same value).
    if(this.locked||!this.form)return;
    const value=e.target.type==="checkbox"?e.target.checked:e.target.value;
    if(this.draft[key]===value)return;
    this.draft={...this.draft,[key]:value};
  }
  @action closeForm(){if(!this.locked)this.reset();}
  @action async save(e){
    e.preventDefault();if(this.locked||!this.form)return;
    const op=this.form.op;
    if(op==="new_pond"){
      this.busy=true;this.error="";
      try{const r=await ajax(BASE+"/ponds.json",{type:"POST",data:this.draft});this.ponds=r.ponds;this.pondId=String(r.pond_id);this.tab="seats";this.selected=1;this.report=null;this.history=null;this.update(await ajax(this.path+".json"));this.reset();}
      catch(err){this.setError(err);}finally{this.busy=false;}return;
    }
    if(op==="checkout"&&!window.confirm("Xác nhận đã thực thu "+this.checkoutTotal+" và trả ô? Hóa đơn đã thanh toán không sửa trực tiếp."))return;
    if(op==="cancel_visit"&&!window.confirm("Hủy toàn bộ lượt câu chưa thu tiền? Dữ liệu được giữ trong lịch sử."))return;
    this.pending=makeRequest(op,this.draft,this.profile.revision,newKey());
    await this.sendPending();
  }
  @action async retry(){if(!this.busy&&this.pending)await this.sendPending();}
  async sendPending(){
    const request=this.pending;this.busy=true;this.error="";
    try{
      const response=await ajax(this.path+"/command.json",{type:"POST",data:request});
      this.update(response);this.history=null;
      if(request.operation==="move")this.selected=Number(JSON.parse(request.payload).seat);
      this.pending=null;this.form=null;this.draft={};this.notice=operationNames[request.operation]+" thành công.";
      if(this.tab==="reports"){try{await this.fetchReport();}catch(e){this.report=null;this.setError(e);}}
      if(this.tab==="seats"&&window.matchMedia("(max-width: 760px)").matches) requestAnimationFrame(()=>document.querySelector(".sm-seat-detail")?.scrollIntoView({block:"nearest",behavior:"smooth"}));
    }catch(e){
      const status=e?.jqXHR?.status??e?.status;
      this.setError(e);
      if(status>=400&&status<500){this.pending=null;if(status===403||status===404){this.data=null;this.report=null;this.history=null;this.form=null;this.draft={};if(status===403)this.ponds=[];}}
      else{this.error+=" · Chưa rõ đã lưu hay chưa. Bấm Gửi lại cùng yêu cầu hoặc tải lại để kiểm tra.";}
    }finally{this.busy=false;}
  }

  get showSeats(){return this.tab==="seats";}
  get showServices(){return this.tab==="services";}
  get showCustomers(){return this.tab==="customers";}
  get showReports(){return this.tab==="reports";}
  get showSettings(){return this.tab==="settings";}
  get plans(){return this.data.plans.map(p=>({...p,priceLabel:money(p.price)}));}

  <template>
    <section class="sm-shell">
      <header class="sm-header">
        <div><div class="sm-brand">SORAE MANAGER</div><h1>Quản lý hồ câu</h1></div>
        <a class="sm-live-link" href="/giai-dau">SORAE TRỰC TIẾP ↗</a>
      </header>
      <div class="sm-toolbar">
        <label class="sm-grow">Hồ đang quản lý
          <select value={{this.pondId}} disabled={{this.locked}} {{on "change" this.choosePond}}>
            <option value="">— Chọn hồ câu —</option>
            {{#each this.pondOptions key="id" as |p|}}<option value={{p.id}} selected={{p.selected}}>{{p.name}}</option>{{/each}}
          </select>
        </label>
        <button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "new_pond" null)}}>+ Hồ mới</button>
        <button type="button" class="btn" disabled={{this.busy}} {{on "click" this.refresh}}>Tải lại</button>
      </div>
      {{#if this.error}}<div class="sm-error" role="alert">{{this.error}}</div>{{/if}}
      {{#if this.notice}}<div class="sm-notice" role="status">{{this.notice}}</div>{{/if}}
      {{#if this.pending}}<div class="sm-alert"><button type="button" class="btn btn-primary" disabled={{this.busy}} {{on "click" this.retry}}>Gửi lại cùng yêu cầu</button></div>{{/if}}

      {{#if this.form}}
        <form class="sm-panel sm-form" {{on "submit" this.save}}>
          <div class="sm-title"><h2>{{this.formTitle}}</h2><button type="button" class="btn" disabled={{this.locked}} {{on "click" this.closeForm}}>Đóng</button></div>
          {{#if this.showCheckout}}<div class="sm-checkout">Phải thu: <strong>{{this.checkoutTotal}}</strong></div>{{/if}}
          <fieldset disabled={{this.locked}}>
            {{#if this.showPicker}}<label>{{if this.productPicker "Tìm sản phẩm" "Tìm khách quen"}}<input type="search" value={{this.pickerQuery}} {{on "input" this.searchPicker}} /></label>{{/if}}
            {{#each this.fields key="key" as |f|}}
              {{#if f.isCheckbox}}
                <label class="sm-check"><input type="checkbox" data-sm-field={{f.name}} checked={{f.value}} {{on "change" (fn this.changeField f.name)}} />{{f.label}}</label>
              {{else}}
                <label>{{f.label}}
                  {{#if f.isSelect}}
                    <select data-sm-field={{f.name}} required={{f.required}} value={{f.value}} {{on "change" (fn this.changeField f.name)}}>
                      {{#each f.options key="value" as |o|}}<option value={{o.value}} selected={{o.selected}}>{{o.label}}</option>{{/each}}
                    </select>
                  {{else if f.isTextarea}}
                    <textarea data-sm-field={{f.name}} rows="2" maxlength={{f.max}} value={{f.value}} {{on "input" (fn this.changeField f.name)}}></textarea>
                  {{else}}
                    <input data-sm-field={{f.name}} type={{f.type}} value={{f.value}} required={{f.required}} min={{f.min}} max={{f.max}} maxlength={{f.max}} step="1" {{on "input" (fn this.changeField f.name)}} />
                  {{/if}}
                </label>
              {{/if}}
            {{/each}}
          </fieldset>
          <button class="btn btn-primary" type="submit" disabled={{this.locked}}>Xác nhận lưu</button>
        </form>
      {{/if}}

      {{#if this.data}}
        {{#if this.profile}}
          <div class="sm-kpis">
            <div><span>Đã thu hôm nay</span><strong>{{this.paid}}</strong></div>
            <div><span>Đang câu</span><strong>{{this.occupied}} / {{this.profile.seat_count}}</strong></div>
            <div><span>Chưa thu</span><strong>{{this.unpaid}}</strong></div>
            <div><span>Sắp / đã hết ca</span><strong>{{this.ending}} ô</strong></div>
          </div>
          <nav class="sm-nav" aria-label="Phân hệ">
            {{#each this.nav key="value" as |t|}}<button type="button" class="btn {{if t.active 'sm-active'}}" aria-pressed={{t.active}} disabled={{this.locked}} {{on "click" (fn this.changeTab t.value)}}>{{t.label}}</button>{{/each}}
          </nav>
          {{#if this.activeEvents.length}}<div class="sm-alert">Hồ có chương trình SORAE TRỰC TIẾP đang chạy/chờ tổng kết. Ô câu hằng ngày không tự đồng bộ với ô giải đấu. Kiểm tra trước khi nhận khách.</div>{{/if}}
          {{#if this.showSeats}}
            <div class="sm-workspace">
              <section class="sm-panel sm-grid-panel">
                <div class="sm-title"><h2>Sơ đồ ô câu</h2><span>{{this.bookingCount}} đặt trước</span></div>
                <div class="sm-legend"><span class="sm-free">Trống</span><span class="sm-occupied">Đang câu</span><span class="sm-ending">Sắp hết</span><span class="sm-late">Hết ca</span><span class="sm-reserved">Đặt trước</span></div>
                <div class="sm-seats">
                  {{#each this.seats key="number" as |s|}}
                    <button class={{s.css}} type="button" title={{s.label}} aria-label={{s.label}} aria-pressed={{s.selected}} disabled={{this.locked}}
                      {{on "click" (fn this.selectSeat s.number)}}><strong>{{s.number}}</strong>{{#if s.time}}<small>{{s.time}}</small>{{/if}}</button>
                  {{/each}}
                </div>
              </section>
              <section class="sm-panel sm-seat-detail">
                <div class="sm-title"><h2>Ô {{this.selected}}</h2><span>{{this.current.label}}</span></div>
                {{#if this.visit}}
                  <p><strong>{{if this.visit.guest_name this.visit.guest_name "Khách lẻ"}}</strong> · {{this.visit.fish_count}} cá</p>
                  <p class="sm-muted">{{this.selectedTime}}</p>
                  <div class="sm-actions">
                    {{#if this.orderReady}}<button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "add_service" null)}}>+ Dịch vụ</button>{{else}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.changeTab "services")}}>Tạo dịch vụ</button>{{/if}}
                    {{#if this.receiveReady}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "extend" null)}}>Nối ca</button>{{/if}}
                    <button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "record_catch" null)}}>Báo / cân cá</button>
                    {{#if this.moveChoices.length}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "move" null)}}>Đổi ô</button>{{/if}}
                  </div>
                  <div class="sm-bill">
                    {{#each this.visibleLines key="id" as |l|}}
                      <div class="sm-row {{if l.voided_at 'sm-void'}}"><div><strong>{{l.name}}</strong><small>{{l.quantity}} × {{l.unitLabel}} / {{l.unit}}{{#if l.voided_at}} · Đã hủy: {{l.void_reason}}{{/if}}</small></div><b>{{l.total}}</b>{{#if l.canVoid}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_line" l)}}>Hủy</button>{{/if}}</div>
                    {{/each}}
                    <div class="sm-row"><span>Tiền ca</span><b>{{this.fee}}</b></div><div class="sm-row"><span>Dịch vụ</span><b>{{this.service}}</b></div>
                    <div class="sm-total"><span>Phải thu</span><strong>{{this.selectedTotal}}</strong></div>
                    <button type="button" class="btn btn-primary sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "checkout" null)}}>Thanh toán & trả ô</button>
                    <button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "cancel_visit" null)}}>Hủy lượt chưa thu</button>
                  </div>
                  {{#if this.visibleCatches.length}}
                    <details><summary>Lịch sử cá lên</summary>{{#each this.visibleCatches key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><span>{{r.label}} {{r.species}}</span>{{#unless r.voided_at}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_catch" r)}}>Hủy</button>{{/unless}}</div>{{/each}}</details>
                  {{/if}}
                {{else}}
                  {{#if this.booking}}<p><strong>{{this.booking.guest_name}}</strong> · {{this.bookingTime}}</p><p>{{this.booking.note}}</p>{{/if}}
                  {{#if this.receiveReady}}
                    <button type="button" class="btn btn-primary sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "receive" null)}}>{{if this.booking "Khách đến – nhận ô" "Nhận ô"}}</button>
                  {{else}}<p>Chưa có ca câu đang bán. Vào Thiết lập để tạo giá ca.</p>{{/if}}
                  {{#if this.booking}}
                    <button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "cancel_booking" null)}}>Hủy đặt ô</button>
                  {{else}}<button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "book" null)}}>Đặt trước</button>{{/if}}
                {{/if}}
              </section>
            </div>
          {{else if this.showServices}}
            <section class="sm-panel"><div class="sm-title"><h2>Bảng giá dịch vụ riêng</h2></div>
              <div class="sm-toolbar"><button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "save_category" null)}}>+ Nhóm</button>
                {{#if this.data.categories.length}}<button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "save_product" null)}}>+ Dịch vụ</button>{{/if}}
                <input class="sm-grow" placeholder="Tìm dịch vụ" aria-label="Tìm dịch vụ" value={{this.query}} {{on "input" this.searchProducts}} />
              </div>
              {{#each this.catalog key="id" as |c|}}
                <div class="sm-section-title"><strong>{{c.name}} {{unless c.active "· Ngừng bán"}}</strong><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "save_category" c)}}>Sửa nhóm</button></div>
                {{#each c.products key="id" as |p|}}<div class="sm-row"><div><strong>{{p.name}}</strong><small>{{p.unit}} {{unless p.active "· Ngừng bán"}}</small></div><b>{{p.priceLabel}}</b><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "save_product" p)}}>Sửa</button></div>{{else}}<p class="sm-muted">Chưa có dịch vụ phù hợp.</p>{{/each}}
              {{else}}<p>Tạo nhóm đầu tiên (ví dụ Nước uống, Đồ ăn, Mồi câu), rồi thêm sản phẩm và đơn giá.</p>{{/each}}
            </section>
          {{else if this.showCustomers}}
            <section class="sm-panel">
              <div class="sm-title"><h2>Khách quen / thân thiết</h2><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "save_customer" null)}}>+ Khách</button></div>
              {{#if this.history}}<div class="sm-receipt"><div class="sm-title"><h3>Lịch sử · {{this.history.customer.name}}</h3><button type="button" class="btn btn-small" {{on "click" this.closeHistory}}>Đóng</button></div>
                {{#each this.historyRows key="id" as |v|}}<div class="sm-row"><div><strong>Ô {{v.seat}} · {{v.statusLabel}}</strong><small>{{v.time}}</small></div><b>{{v.amountLabel}}</b></div>{{else}}<p>Chưa có lượt câu.</p>{{/each}}
                <div class="sm-pager">{{#if this.historyPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.pageHistory -1)}}>Trước</button>{{/if}}<span>Trang {{this.history.page}} · {{this.history.total}} lượt</span>{{#if this.historyNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.pageHistory 1)}}>Sau</button>{{/if}}</div></div>{{/if}}
              <input placeholder="Tìm tên, điện thoại, nhóm" aria-label="Tìm khách" value={{this.customerQuery}} {{on "input" this.searchCustomers}} />
              {{#each this.customers key="id" as |c|}}<div class="sm-row sm-customer"><div><strong>{{c.name}}</strong><small>{{c.phone}} · {{c.tier}} {{unless c.active "· Ngừng sử dụng"}}</small><small>{{c.visits}} lượt đã thanh toán · {{c.spentLabel}} · Lần cuối: {{c.lastLabel}}</small><p>{{c.note}}</p></div><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openHistory c.id 1)}}>Lịch sử</button><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "save_customer" c)}}>Sửa</button></div>{{else}}<p>Chưa có khách phù hợp. Thêm khách quen để chọn khi nhận hoặc đặt ô; khách lẻ không cần nhập tên.</p>{{/each}}
            </section>
          {{else if this.showReports}}
            <section class="sm-panel"><div class="sm-title"><h2>Thu chi theo ngày</h2><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" null)}}>+ Ghi chi hôm nay</button></div>
              <div class="sm-toolbar"><input type="date" aria-label="Ngày báo cáo" value={{this.day}} {{on "input" this.changeDay}} /><button type="button" class="btn" disabled={{this.locked}} {{on "click" this.loadReport}}>Xem báo cáo</button></div>
              {{#if this.report}}
                <a class="btn" href={{this.csvPath}} download>Xuất CSV cho Excel</a><p class="sm-muted">Ngày {{this.report.summary.date}} · giờ Việt Nam · chỉ tính tiền đã thu và khoản chi đã ghi, không phải lợi nhuận kế toán.</p>
                <div class="sm-report-grid">{{#each this.reportSummary key="label" as |r|}}<div><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                <h3>Hóa đơn / lượt đã đóng ({{this.report.total}})</h3>
                {{#each this.receipts key="id" as |r|}}<div class="sm-row"><div><strong>#{{r.id}} · Ô {{r.seat}} · {{if r.guest_name r.guest_name "Khách lẻ"}}</strong><small>{{r.time}} · {{if r.cancelled "Đã hủy" r.methodLabel}}</small></div><b>{{r.paidLabel}}</b><button type="button" class="btn btn-small" {{on "click" (fn this.toggleReceipt r.id)}}>Chi tiết</button></div>
                  {{#if r.opened}}<div class="sm-receipt"><p>Trước giảm: {{r.subtotalLabel}} · Giảm: {{r.discountLabel}}</p>{{#if r.payment_note}}<p>{{r.payment_note}}</p>{{/if}}{{#each r.lineRows key="id" as |l|}}<div class="sm-row {{if l.voided_at 'sm-void'}}"><span>{{l.quantity}} × {{l.name}}</span><b>{{l.total}}</b></div>{{/each}}</div>{{/if}}
                {{else}}<p>Chưa có hóa đơn ngày này.</p>{{/each}}
                <div class="sm-pager">{{#if this.receiptPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "receipt" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.page}}</span>{{#if this.receiptNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "receipt" 1)}}>Sau</button>{{/if}}</div>
                <h3>Chi phí ({{this.report.expense_total}})</h3>{{#each this.expenses key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}}</strong><small>{{r.time}} · {{r.note}}</small></div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_expense" r)}}>Hủy</button>{{/unless}}</div>{{else}}<p>Chưa ghi chi phí.</p>{{/each}}
                <div class="sm-pager">{{#if this.expensePrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "expense" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.expense_page}}</span>{{#if this.expenseNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "expense" 1)}}>Sau</button>{{/if}}</div>
                <details><summary>Nhật ký thao tác ({{this.report.audit_total}})</summary>{{#each this.audit key="id" as |r|}}<div class="sm-row"><div><strong>{{r.label}}</strong><small>{{r.time}} · Tài khoản ID {{r.actor_id}}</small><small>{{r.detail}}</small></div></div>{{/each}}<div class="sm-pager">{{#if this.auditPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "audit" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.audit_page}}</span>{{#if this.auditNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "audit" 1)}}>Sau</button>{{/if}}</div></details>
              {{/if}}
            </section>
          {{else if this.showSettings}}
            <section class="sm-panel"><div class="sm-title"><h2>Thiết lập hồ</h2><button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "configure" null)}}>Sửa</button></div>
              <p>{{this.data.pond.name}} · {{this.data.pond.address}}</p><p>{{this.profile.seat_count}} ô · nhắc trước {{this.profile.warning_minutes}} phút</p>
              <div class="sm-title"><h3>Giá ca câu & nối ca</h3><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "save_plan" null)}}>+ Ca câu</button></div>
              {{#each this.plans key="id" as |p|}}<div class="sm-row"><div><strong>{{p.name}}</strong><small>{{p.minutes}} phút · {{if p.active "Đang bán" "Ngừng bán"}}</small></div><b>{{p.priceLabel}}</b><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "save_plan" p)}}>Sửa</button></div>{{else}}<p>Tạo các ca theo quy định của hồ. Giá và thời lượng do chủ hồ quyết định.</p>{{/each}}
            </section>
          {{else}}
            <section class="sm-panel"><h2>Giải đấu & sự kiện cùng hồ</h2><p>Thông tin này dùng ID hồ của SORAE TRỰC TIẾP. Không tự đưa tiền câu, khách quen hay cá hằng ngày vào giải.</p>
              {{#each this.liveEvents key="id" as |t|}}<div class="sm-row"><div><strong>{{t.title}}</strong><small>{{t.time}} · {{t.stateLabel}}</small></div><a class="btn" href={{t.path}}>Mở</a></div>{{else}}<p>Chưa có chương trình liên kết.</p>{{/each}}<a class="btn btn-primary" href="/giai-dau">Mở SORAE TRỰC TIẾP</a>
            </section>
          {{/if}}
        {{else}}
          <section class="sm-panel"><h2>{{this.data.pond.name}}</h2><p>Hồ đã có trong Sorae. Kích hoạt quản lý hằng ngày để dùng bảng giá và dữ liệu riêng.</p><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" this.activate}}>Kích hoạt quản lý</button></section>
        {{/if}}
      {{else}}
        <section class="sm-panel"><h2>Chọn hồ câu</h2><p>Dùng hồ đã có từ SORAE TRỰC TIẾP hoặc tạo cơ sở mới. Mỗi hồ có dữ liệu quản lý độc lập.</p></section>
      {{/if}}
    </section>
  </template>

}
