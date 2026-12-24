import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { on } from "@ember/modifier";
import { fn } from "@ember/helper";
import { ajax } from "discourse/lib/ajax";
import { getOwner } from "@ember/application";
import { clock } from "../lib/manager-format";
import { money, localDate, stamp, duration, seatRows, activeCatalog, formField as field, makeRequest } from "../lib/manager-format";

const BASE="/quan-ly-ho-cau";
const tabs=[["seats","Điều hành"],["services","Dịch vụ"],["customers","Khách quen"],["reports","Thu chi"],["finance","Đối soát"],["settings","Thiết lập"],["live","Giải đấu"]];
const payments=[{value:"cash",label:"Tiền mặt"},{value:"transfer",label:"Chuyển khoản"},{value:"other",label:"Khác"}];
const operationNames={configure:"Thiết lập hồ",save_category:"Lưu nhóm dịch vụ",save_product:"Lưu dịch vụ",save_plan:"Lưu ca câu",save_customer:"Lưu khách quen",book:"Đặt ô",move_booking:"Đổi ô đặt trước",edit_session:"Sửa giờ ca",edit_guest:"Sửa cần thủ",add_services:"Thêm dịch vụ",cancel_booking:"Hủy đặt ô",receive:"Nhận ô",extend:"Nối ca",add_service:"Thêm dịch vụ",void_line:"Hủy dòng dịch vụ",move:"Đổi ô",record_catch:"Báo cá / cân cá",void_catch:"Hủy báo cá",checkout:"Thanh toán và trả ô",pay:"Thu tiền",release:"Trả ô",link_tournament:"Liên kết giải đấu",cancel_visit:"Hủy lượt câu",add_expense:"Ghi chi phí",void_expense:"Hủy chi phí",save_program_finance:"Thiết lập phí giải & ngân sách",add_income:"Ghi thu khác",void_income:"Hủy thu khác",link_history:"Đối soát lượt đã trả ô",new_pond:"Tạo hồ câu"};
const choice=(value,label)=>({value:String(value),label});
const expenseKinds=[["other","Chi khác"],["stock","Nhập vật tư / dịch vụ"],["fish","Cá thả"],["labor","Nhân công"],["utilities","Điện nước"],["event","Tổ chức chương trình"],["award","Tiền thưởng giải"],["rung","Rung"],["gift","WinWin / quà"]].map(([v,l])=>choice(v,l));
const incomeKinds=[choice("sponsor","Tài trợ"),choice("other","Thu khác (không phải thu tiền lượt)")];
const localTime=(d)=>{if(!d)return "";const pieces=Object.fromEntries(new Intl.DateTimeFormat("en-CA",{timeZone:"Asia/Ho_Chi_Minh",year:"numeric",month:"2-digit",day:"2-digit",hour:"2-digit",minute:"2-digit",hourCycle:"h23"}).formatToParts(new Date(d)).map(p=>[p.type,p.value]));return pieces.year+"-"+pieces.month+"-"+pieces.day+"T"+pieces.hour+":"+pieces.minute;};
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
  @tracked programId="";
  @tracked finance=null;
  @tracked financeFrom="";
  @tracked financeTo="";
  @tracked serviceGroup="";
  @tracked cart={};
  @tracked advanced=false;
  @tracked manualEnd=false;
  @tracked billOpen=true;
  @tracked catchItem=null;
  @tracked historyOpen=false;
  @tracked liveHistory=[];
  refreshing=false;
  reportAfterReceive=false;
  get embedded(){return Boolean(this.args.embedded);}
  get liveWeighComponent(){return getOwner(this).factoryFor("component:sorae-live-weigh-shared")?.class;}
  get compactCustomer(){return ["receive","edit_guest"].includes(this.form?.op)&&!(this.form.op==="receive"&&this.booking);}
  get guestSuggestions(){
    if(!this.compactCustomer||this.draft.customer_id)return [];
    const n=this.draft.guest_name||"",p=this.draft.guest_phone||"";
    if(!n.trim()&&!p.trim())return [];
    return (this.data?.customers||[]).filter(c=>c.active&&((n.trim()&&matches(n,c.name))||(p.trim()&&matches(p,c.phone)))).sort((a,b)=>(b.last_visit||"").localeCompare(a.last_visit||"")).slice(0,5);
  }
  get servicePicker(){return this.form?.op==="add_services";}
  get serviceGroups(){return [choice("","Tất cả"),...(this.data?.categories||[]).filter(c=>c.active).map(c=>choice(c.id,c.name))].map(c=>({...c,selected:c.value===this.serviceGroup}));}
  get serviceProducts(){return activeCatalog(this.data).filter(p=>!this.serviceGroup||String(p.category_id)===this.serviceGroup).map(p=>({...p,quantity:this.cart[p.id]||0,priceLabel:money(p.price),none:!this.cart[p.id]}));}
  get cartItems(){return Object.entries(this.cart).filter(([,q])=>q>0).map(([product_id,quantity])=>({product_id,quantity}));}
  get cartTotal(){return money(this.cartItems.reduce((sum,r)=>sum+r.quantity*(this.data.products.find(p=>String(p.id)===r.product_id)?.price||0),0));}
  get cartEmpty(){return !this.cartItems.length;}
  get isReceive(){return this.form?.op==="receive";}
  get isClockEdit(){return this.form?.op==="edit_session";}
  get showClock(){return this.isReceive||this.isClockEdit;}
  get startValue(){return this.draft.start_day+"T"+this.draft.start_hour+":"+this.draft.start_minute;}
  get endValue(){
    if(this.manualEnd||this.isClockEdit)return this.draft.end_day+"T"+this.draft.end_hour+":"+this.draft.end_minute;
    const plan=this.activePlans.find(p=>String(p.id)===String(this.draft.plan_id));
    const ms=Date.parse(this.startValue+"+07:00");
    return Number.isFinite(ms)&&plan?localTime(ms+plan.minutes*60000):"";
  }
  get endLabel(){return this.endValue.replace("T"," · ");}
  get visitStart(){return clock(this.visit?.started_at);}
  get visitEnd(){return clock(this.visit?.ends_at);}
  get visitPhone(){return this.visit?.guest_phone||"";}
  get fishingLines(){return this.visibleLines.filter(l=>l.kind!=="service").map(l=>l.kind==="event_fee"?{...l,name:"Khoản thu đã ghi trước nâng cấp"}:l);}
  get serviceLines(){return this.visibleLines.filter(l=>l.kind==="service");}
  get canMoveVisit(){const event=this.data?.live_events?.find(t=>String(t.id)===String(this.visit?.tournament_id));return !this.visit?.tournament_active||event?.competition===false;}
  get currentProgramVisit(){return !this.embedded||!this.visit?.tournament_id||String(this.visit.tournament_id)===String(this.programId);}
  get receiveHere(){return !this.embedded||Boolean(this.preselectEvent);}
  get currentProgramLinked(){return this.visit?.tournament_active;}
  @action async backgroundRefresh(){
    if(document.hidden||this.isDestroying||this.busy||this.pending||this.form||this.catchItem||this.refreshing||!this.pondId||this.tab!=="seats")return;
    const pond=this.pondId;this.refreshing=true;
    try{const r=await ajax(this.path+".json");if(!this.isDestroying&&this.pondId===pond&&!this.busy&&!this.pending&&!this.form&&this.tab==="seats"&&(!this.profile||!r.profile||Number(r.profile.revision)>=Number(this.profile.revision)))this.update(r);}
    catch(e){if([403,404].includes(e?.jqXHR?.status??e?.status)){this.data=null;this.setError(e);}}
    finally{this.refreshing=false;}
  }
  @action chooseGuest(c){if(!this.locked)this.draft={...this.draft,customer_id:String(c.id),guest_name:c.name,guest_phone:c.phone||""};}
  @action clearGuest(){this.draft={...this.draft,customer_id:"",guest_name:"",guest_phone:""};}
  @action setGroup(group){this.serviceGroup=group;}
  @action adjustProduct(id,delta){if(!this.locked)this.cart={...this.cart,[id]:Math.min(1000,Math.max(0,(this.cart[id]||0)+delta))};}
  @action toggleAdvanced(){this.advanced=!this.advanced;}
  @action toggleEnd(){if(!this.manualEnd){const v=this.endValue;if(v)this.draft={...this.draft,end_day:v.slice(0,10),end_hour:v.slice(11,13),end_minute:v.slice(14,16)};}this.manualEnd=!this.manualEnd;}
  @action toggleBill(){this.billOpen=!this.billOpen;}
  @action async toggleHistory(){
    this.historyOpen=!this.historyOpen;this.liveHistory=[];
    if(!this.historyOpen)return;
    if(this.embedded){this.args.onHistory?.();return;}
    const v=this.visit;
    if(v?.tournament_active){
      try{const r=await ajax("/giai-dau/"+v.tournament_id+".json",{data:{manager_pond_id:this.pondId,seat:this.selected}});
        if(this.visit?.id===v.id&&this.historyOpen)this.liveHistory=(r.history||[]).map(r=>({...r,label:stamp(r.weighed_at)+" · "+(r.weight_grams==null?"Chưa cân":(r.weight_grams/1000).toLocaleString("vi-VN")+" kg")}));
      }catch(e){this.setError(e);}
    }
  }
  @action async openCatch(){
    if(this.locked)return;
    if(this.embedded){if(!this.currentProgramVisit||!this.visit?.tournament_active){this.error="Liên kết lượt câu với giải trước khi báo cá.";return;}this.args.onWeigh?.(this.selected);return;}
    if(!this.visit?.tournament_active){this.openForm("record_catch");return;}
    this.busy=true;
    try{const r=await ajax("/giai-dau/"+this.visit.tournament_id+".json",{data:{manager_pond_id:this.pondId,seat:this.selected}});
      if(!r.can_manage||!["running","settling"].includes(r.status)||!this.liveWeighComponent)throw new Error("Giải không còn nhận báo cá hoặc chưa cập nhật plugin.");
      this.catchItem=r;
    }catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action async closeCatch(){this.catchItem=null;await this.backgroundRefresh();}


  constructor() {
    super(...arguments);
    this.ponds=this.args.model?.ponds||[];
    if(this.embedded){
      this.pondId=String(this.args.pondId);this.programId=String(this.args.programId);this.selected=Number(this.args.seat);
      this.busy=true;
      ajax(this.path+".json").then(r=>{if(!this.isDestroying)this.update(r);}).catch(e=>this.setError(e)).finally(()=>{this.busy=false;});
      this.timer=setInterval(()=>{this.now=Date.now()+this.clockOffset;},15000);
      this.syncTimer=setInterval(()=>this.backgroundRefresh(),10000);
      return;
    }
    const params=new URLSearchParams(window.location?.search||"");
    const preselected=params.get("pond_id");
    if(this.ponds.some(p=>String(p.id)===preselected)){
      this.pondId=preselected;
      this.selected=Math.max(1,Number(params.get("seat"))||1);
      this.programId=/^\d+$/.test(params.get("program_id")||"")?params.get("program_id"):"";
      if(tabs.some(([id])=>id===params.get("tab")))this.tab=params.get("tab");
      this.busy=true;
      ajax(this.path+".json").then(async r=>{
        if(this.pondId!==preselected||this.isDestroying)return;
        this.update(r);
        if(this.profile&&this.tab==="finance")await this.fetchFinance();
        if(this.profile&&this.tab==="reports")await this.fetchReport();
      }).catch(err=>this.setError(err)).finally(()=>{
        this.busy=false;
        const ref=params.get("expense_ref");
        if(this.finance?.tournament&&!this.error&&ref&&ref.length<=120){
          this.openForm("add_expense",{prefill:true,tournament_id:this.programId,reference:ref,
            name:(params.get("expense_name")||"Chi thưởng").slice(0,120),category:["gift","rung"].includes(params.get("expense_category"))?params.get("expense_category"):"award"});
        }
      });
    }
    this.timer=setInterval(()=>{this.now=Date.now()+this.clockOffset;},15000);
    this.syncTimer=setInterval(()=>this.backgroundRefresh(),10000);
  }
  willDestroy(){super.willDestroy();clearInterval(this.timer);clearInterval(this.syncTimer);}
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
  get planChoices(){return this.activePlans.map(p=>choice(p.id,p.name+" · "+duration(p.minutes)+" · "+money(p.price)));}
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
  get checkoutTotal(){return money(Math.max(0,(this.visit?.subtotal||0)-(this.visit?.paid_amount||0)-(this.visit?.award_credit||0)-Number(this.draft.discount||0)));}
  get selectedTotal(){return money(this.visit?.subtotal);}
  get balanceLabel(){return money(this.visit?.balance);}
  get paidLabel(){return money(this.visit?.paid_amount);}
  get paymentState(){const v=this.visit;return !v?"":v.balance===0?"Đã tất toán":v.paid_amount>0||v.award_credit>0?"Đã thu / cấn một phần":"Chưa thanh toán";}
  get hasBalance(){return this.visit?.balance>0;}
  get integrationReady(){return this.data?.integration_available;}
  get eventChoices(){return (this.data?.live_events||[]).filter(t=>t.capacity===this.profile.seat_count&&((t.mode==="live"&&["open","running"].includes(t.status))||(t.mode==="registered"&&["closed","running"].includes(t.status)))&&Date.parse(t.ends_at)>this.now).map(t=>choice(t.id,t.title));}
  get bookingEvents(){return [choice("","Không liên kết giải"),...this.eventChoices.filter(o=>this.data.live_events.some(t=>String(t.id)===o.value&&t.mode==="live"))];}
  get receiveEvents(){return [choice("","Không liên kết giải"),...this.eventChoices];}
  get policyChoices(){return [choice("base","Đã gồm trong giá ca"),choice("free","Miễn phí giải (vẫn thu ca câu)"),choice("surcharge","Thu phụ phí giải riêng")];}
  get feeChoices(){return [choice("preset","Áp dụng phí đã thiết lập của chương trình"),...this.policyChoices];}
  get preselectEvent(){
    if(this.eventChoices.some(x=>x.value===this.programId))return this.programId;
    if(this.embedded)return "";
    const running=this.eventChoices.filter(x=>this.data.live_events.some(t=>String(t.id)===x.value&&t.status==="running"));
    return running.length===1?running[0].value:"";
  }
  get programOptions(){
    const events=(this.data?.live_events||[]).map(t=>choice(t.id,t.title));
    if(this.programId&&!events.some(o=>o.value===this.programId))events.unshift(choice(this.programId,this.finance?.tournament?.title||"Chương trình #"+this.programId));
    return [choice("","Toàn hồ / không gắn giải"),...events];
  }
  get selectedPrograms(){return this.programOptions.map(o=>({...o,selected:o.value===this.programId}));}
  get selectedProgram(){return this.finance?.tournament;}
  get financeParams(){return {tournament_id:this.programId||undefined,from:this.financeFrom||undefined,to:this.financeTo||undefined};}
  get financeExport(){const p=new URLSearchParams();for(const [k,v] of Object.entries(this.financeParams))if(v)p.set(k,v);return this.path+"/finance.csv?"+p.toString();}
  get financeSummary(){const x=this.finance?.summary;if(!x)return [];return [["Thực thu",x.received],["Thực chi",x.cash_expense],["Tiền thu trừ chi",x.cash_net],["Thu từ lượt câu",x.payment_received],["Thu tài trợ/khác",x.other_income],["Giá trị thưởng/quà",x.award_value],["Cấn trừ thưởng (phi tiền)",x.credit_offset],["Giá trị toàn bộ hóa đơn",x.billed],["Tiền ca",x.fishing],["Phí giải",x.event_fee],["Dịch vụ",x.service],["Giảm giá",x.discount],["Còn phải thu hiện tại",x.receivable]].map(([label,v])=>({label,value:money(v)}));}
  get financePolicy(){const p=this.finance?.settings||{};return {...p,feeLabel:this.policyChoices.find(x=>x.value===p.fee_mode)?.label||"Đã gồm trong giá ca",surchargeLabel:money(p.surcharge),budgetLabel:money(p.budget)};}
  get financeVisitRows(){return (this.finance?.visits||[]).map(v=>({...v,balanceLabel:money(v.balance),paidLabel:money(v.paid_amount),creditLabel:money(v.award_credit),totalLabel:money(v.subtotal),canPay:v.balance>0,canLinkHistory:!v.tournament_id&&v.status!=="open",stateLabel:({open:"Đang câu",released:"Đã trả còn nợ",paid:"Đã tất toán"})[v.status],path:BASE+"?pond_id="+encodeURIComponent(this.pondId)+"&seat="+v.seat+"&program_id="+encodeURIComponent(v.tournament_id||"")}));}
  get financePayments(){return (this.finance?.payments||[]).map(r=>({...r,amountLabel:money(r.amount),time:stamp(r.paid_at),methodLabel:payments.find(p=>p.value===r.payment_method)?.label}));}
  get financeIncomes(){return (this.finance?.incomes||[]).map(r=>({...r,amountLabel:money(r.amount),time:stamp(r.received_at),methodLabel:payments.find(p=>p.value===r.payment_method)?.label}));}
  get financeExpenses(){return (this.finance?.expenses||[]).map(r=>({...r,amountLabel:money(r.amount),cashLabel:money(r.cash_amount),creditLabel:money(r.credit_amount),time:stamp(r.spent_at),categoryLabel:expenseKinds.find(p=>p.value===r.category)?.label}));}
  get financePagePrev(){return (this.finance?.page||1)>1;}
  get financePageNext(){return this.finance&&this.finance.page*50<this.finance.summary.visits;}
  get ledgerPrev(){return (this.finance?.ledger_page||1)>1;}
  get ledgerNext(){const r=this.finance;return r&&r.ledger_page*100<Math.max(r.summary.payment_count,r.summary.income_count,r.summary.expense_count);}
  get hasProgram(){return Boolean(this.programId);}
  get programControlPath(){return this.managerEventsPath+"&id="+encodeURIComponent(this.programId);}
  get eventFeeLabel(){return money(this.visit?.event_fee);}
  get awardCreditLabel(){return money(this.visit?.award_credit);}
  get reportIncomes(){return (this.report?.incomes||[]).map(r=>({...r,amountLabel:money(r.amount),time:stamp(r.received_at)}));}
  
  get canLink(){return this.integrationReady&&this.eventChoices.length&&!this.visit?.tournament_id;}
  get managerEventsPath(){return BASE+"/giai-dau?pond_id="+encodeURIComponent(this.pondId);}
  get weighPath(){return this.managerEventsPath+"&id="+this.visit?.tournament_id+"&seat="+this.selected;}
  get debts(){return (this.data?.debts||[]).map(v=>({...v,balanceLabel:money(v.balance),time:stamp(v.closed_at)}));}

  get fee(){return money(this.visit?.fee);}
  get service(){return money(this.visit?.service);}
  get selectedTime(){return this.visit?stamp(this.visit.started_at)+" – "+stamp(this.visit.ends_at):"";}
  get bookingTime(){return stamp(this.booking?.arrival_at);}
  get visibleLines(){return (this.visit?.lines||[]).map(l=>({...l,total:money(l.unit_price*l.quantity),unitLabel:money(l.unit_price),canVoid:l.kind==="service"&&!l.voided_at}));}
  get visibleCatches(){return (this.visit?.catches||[]).map(r=>({...r,label:r.quantity+" cá"+(r.grams?" · "+(r.grams/1000).toLocaleString("vi-VN")+" kg":" · chưa cân")}));}
  get orderReady(){return activeCatalog(this.data).length>0;}
  get showPicker(){return ["book","add_service"].includes(this.form?.op)&&!(this.form?.op==="receive"&&this.booking);}
  get productPicker(){return this.form?.op==="add_service";}
  get receiveReady(){return this.activePlans.length>0;}
  get bookReady(){return !this.current?.visit&&!this.booking;}
  get moveChoices(){return this.seats.filter(s=>s.state==="free").map(s=>choice(s.number,"Ô "+s.number));}
  get activeEvents(){return (this.data?.live_events||[]).filter(t=>["running","settling"].includes(t.status));}
  get liveEvents(){return (this.data?.live_events||[]).map(t=>({...t,path:this.integrationReady?this.managerEventsPath+"&id="+t.id:"/giai-dau/"+encodeURIComponent(t.public_slug)+"?manage=true",financePath:BASE+"?pond_id="+encodeURIComponent(this.pondId)+"&tab=finance&program_id="+t.id,time:stamp(t.starts_at),stateLabel:({open:"Mở",closed:"Đã chốt",running:"Đang chạy",settling:"Chờ tổng kết",finished:"Đã kết thúc",cancelled:"Đã hủy"})[t.status]}));}
  get csvPath(){return this.path+"/report.csv?day="+encodeURIComponent(this.report?.summary.date||this.day);}
  get historyRows(){return (this.history?.visits||[]).map(v=>({...v,time:stamp(v.started_at),amountLabel:money(v.paid_amount),statusLabel:({open:"Đang câu",paid:"Đã thu",released:"Trả ô còn nợ",cancelled:"Đã hủy"})[v.status]}));}
  get historyPrev(){return (this.history?.page||1)>1;}
  get historyNext(){return this.history&&this.history.page*50<this.history.total;}
  get reportSummary(){
    if(!this.report)return [];
    const s=this.report.summary;
    return [["Thực thu",s.paid],["Thu từ lượt",s.visit_paid],["Thu khác",s.other_income],["Tiền ca lượt đóng",s.fee],["Phí giải lượt đóng",s.event_fee],["Dịch vụ lượt đóng",s.service],["Cấn trừ thưởng",s.award_credit],["Giảm giá lượt đóng",s.discount],["Tiền mặt",s.cash],["Chuyển khoản",s.transfer],["Khác",s.other],["Thực chi",s.expenses],["Thu trừ chi đã ghi",s.paid-s.expenses]].map(([label,v])=>({label,value:money(v)}));
  }
  get receipts(){return (this.report?.receipts||[]).map(v=>({...v,opened:this.receiptId===v.id,hasDebt:v.status==="released"&&v.balance>0,paidLabel:money(v.paid_amount),subtotalLabel:money(v.subtotal),discountLabel:money(v.discount),time:stamp(v.closed_at),cancelled:v.status==="cancelled",statusLabel:({paid:"Đã thu đủ",released:"Còn nợ",cancelled:"Đã hủy"})[v.status],methodLabel:payments.find(p=>p.value===v.payment_method)?.label||"—",creditLabel:money(v.award_credit),lineRows:v.lines.map(l=>({...l,total:money(l.unit_price*l.quantity)}))}));}
  get paymentRows(){return (this.report?.payments||[]).map(r=>({...r,amountLabel:money(r.amount),time:stamp(r.paid_at),methodLabel:payments.find(p=>p.value===r.payment_method)?.label}));}
  get expenses(){return (this.report?.expenses||[]).map(r=>({...r,amountLabel:money(r.amount),cashLabel:money(r.cash_amount),creditLabel:money(r.credit_amount),time:stamp(r.spent_at)}));}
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
    const select=(key,label,options)=>field(key,label,"select",options,{required:!["customer_id","tournament_id"].includes(key)});
    const active=field("active","Đang hoạt động","checkbox");
    const reason=field("reason","Lý do","text",null,{required:true,max:250});
    const timeOpts=n=>Array.from({length:n},(_,i)=>choice(String(i).padStart(2,"0"),String(i).padStart(2,"0")));
    const startFields=[field("start_day","Ngày nhận ô","date",null,{required:true}),select("start_hour","Giờ nhận (24h)",timeOpts(24)),select("start_minute","Phút",timeOpts(60))];
    const endFields=[field("end_day","Ngày hết ca","date",null,{required:true}),select("end_hour","Giờ hết (24h)",timeOpts(24)),select("end_minute","Phút",timeOpts(60))];
    switch(f.op){
      case "new_pond":rows=[field("name","Tên hồ câu","text",null,{required:true,max:140}),field("address","Địa chỉ","text",null,{required:true,max:250})];break;
      case "configure":rows=[number("seat_count","Số ô",1,500),number("warning_minutes","Nhắc trước khi hết ca (phút)",1,180)];break;
      case "save_category":rows=[field("name","Tên nhóm dịch vụ","text",null,{required:true,max:80}),active];break;
      case "save_product":rows=[select("category_id","Danh mục",this.categoryChoices),name("Tên sản phẩm / dịch vụ"),field("unit","Đơn vị (lon, suất, gói...)","text",null,{required:true,max:40}),number("price","Giá bán (đ)",0,100000000),active];break;
      case "save_plan":rows=[field("name","Tên ca / gói nối ca","text",null,{required:true,max:100}),number("minutes","Thời lượng (phút)",1,1440),number("price","Giá (đ)",0,100000000),active];break;
      case "save_customer":rows=[name("Tên khách"),field("phone","Số điện thoại","tel",null,{max:40}),field("tier","Nhóm khách / hạng thành viên","text",null,{max:60}),note("Ghi chú",1000),active];break;
      case "book":rows=[...(this.data?.full_integration_available?[select("tournament_id","Đặt ô cho chương trình",this.bookingEvents)]:[]),select("customer_id","Khách quen",this.customerChoices),field("guest_name","Tên khách (nếu không chọn khách quen)","text",null,{max:120}),field("arrival_at","Giờ dự kiến đến (giờ VN)","datetime-local",null,{required:true}),note()];break;
      case "receive":rows=[select("plan_id","Chọn ca câu",this.planChoices),...startFields,...endFields.map(r=>({...r,hidden:!this.manualEnd})),...(this.integrationReady&&!this.embedded?[select("tournament_id","Giải đấu / sự kiện",this.receiveEvents)]:[]),field("paid_now","Khách đã thanh toán toàn bộ","checkbox"),{...select("payment_method","Hình thức thu",payments),hidden:!this.draft.paid_now},{...note(),hidden:!this.advanced}];break;
      case "move_booking":rows=[select("seat","Ô đặt mới",this.moveChoices)];break;
      case "edit_session":rows=[...startFields,...endFields,reason];break;
      case "edit_guest":rows=[];break;
      case "add_services":rows=[];break;
      case "extend":rows=[select("plan_id","Chọn gói nối ca",this.planChoices)];break;
      case "add_service":rows=[select("product_id","Sản phẩm",this.productChoices),number("quantity","Số lượng",1,1000)];break;
      case "move":rows=[select("seat","Ô mới",this.moveChoices)];break;
      case "record_catch":rows=[number("quantity","Số cá",1,1000),field("grams","Trọng lượng (gram, bỏ trống nếu không cân)","number",null,{min:1,max:1000000}),field("species","Loài cá","text",null,{max:80}),note()];break;
      case "pay":rows=[number("amount","Số tiền thực thu (đ)",1,200000000000000),select("payment_method","Hình thức",payments),note("Ghi chú thanh toán")];break;
      case "release":rows=[field("confirm_unpaid","Xác nhận trả ô kể cả còn nợ","checkbox")];break;
      case "link_tournament":rows=[select("tournament_id","Chương trình",this.eventChoices)];break;
      case "checkout":rows=[number("discount","Giảm giá (đ)",0,this.visit?.balance||0),select("payment_method","Hình thức",payments),note("Ghi chú thanh toán")];break;
      case "save_program_finance":rows=[select("fee_mode","Cách tính phí giải",this.policyChoices),field("surcharge","Phụ phí mỗi lượt (đ)","number",null,{min:1,max:100000000}),number("budget","Ngân sách dự kiến (đ)",0,100000000000)];break;
      case "link_history":rows=[number("visit_id","Mã lượt đã trả ô",1,9000000000000000),select("tournament_id","Chương trình cần đối soát",this.programOptions),field("confirm_history","Tôi xác nhận lượt này thực sự tham gia chương trình","checkbox")];break;
      case "add_expense":rows=[select("tournament_id","Chương trình (nếu có)",this.programOptions),select("category","Loại chi",expenseKinds),name("Nội dung chi"),number("amount","Tổng giá trị khoản chi (đ)",1,1000000000),field("credit_amount","Trong đó cấn trừ vào hóa đơn (đ)","number",null,{min:0,max:1000000000}),field("visit_id","Mã lượt nhận thưởng (nếu có/cấn trừ)","number",null,{min:1,max:9000000000000000}),field("reference","Mã đối soát duy nhất (bắt buộc với thưởng/Rung/quà)","text",null,{max:120}),select("payment_method","Hình thức chi tiền phần còn lại",payments),note()];break;
      case "add_income":rows=[select("tournament_id","Chương trình (nếu có)",this.programOptions),select("category","Loại thu",incomeKinds),name("Nội dung thu"),number("amount","Số tiền thực nhận (đ)",1,1000000000),field("reference","Mã đối soát (nếu có)","text",null,{max:120}),select("payment_method","Hình thức thu",payments),note()];break;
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
    this.reset();this.busy=true;this.data=null;this.report=null;this.finance=null;this.programId="";this.financeFrom="";this.financeTo="";this.history=null;this.pondId=e.target.value;this.tab="seats";this.selected=1;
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
    try{const index=await ajax(BASE+"/list.json");this.ponds=index.ponds;if(this.pondId){this.update(await ajax(this.path+".json"));if(this.tab==="reports")await this.fetchReport();if(this.tab==="finance")await this.fetchFinance();}}catch(e){this.setError(e);this.data=null;}finally{this.busy=false;}
  }
  @action async changeTab(tab){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();this.tab=tab;this.history=null;
    if(tab==="reports"||tab==="finance"){this.busy=true;try{if(tab==="reports")await this.fetchReport();else await this.fetchFinance();}catch(e){this.setError(e);}finally{this.busy=false;}}
  }
  @action selectSeat(n){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();this.historyOpen=false;this.liveHistory=[];this.selected=n;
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
  async fetchFinance(page=1,ledger_page=1){
    this.finance=await ajax(this.path+"/finance.json",{data:{...this.financeParams,page,ledger_page}});
  }
  @action async selectProgram(e){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?")){e.target.value=this.programId;return;}
    this.reset();this.programId=e.target.value;this.finance=null;this.financeFrom="";this.financeTo="";this.busy=true;
    try{await this.fetchFinance();}catch(err){this.setError(err);}finally{this.busy=false;}
  }
  @action financeDate(key,e){if(!this.locked){this[key]=e.target.value;this.finance=null;}}
  @action async loadFinance(){if(this.locked)return;this.busy=true;this.error="";try{await this.fetchFinance();}catch(e){this.setError(e);}finally{this.busy=false;}}
  @action async financePage(kind,delta){if(this.locked||!this.finance)return;this.busy=true;try{await this.fetchFinance(this.finance.page+(kind==="visit"?delta:0),this.finance.ledger_page+(kind==="ledger"?delta:0));}catch(e){this.setError(e);}finally{this.busy=false;}}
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
      case "book":d={seat:this.selected,tournament_id:this.data?.full_integration_available&&this.bookingEvents.some(x=>x.value===this.preselectEvent)?this.preselectEvent:"",customer_id:"",guest_name:"",arrival_at:"",note:""};break;
      case "cancel_booking":d={booking_id:b?.id,reason:""};break;
      case "receive":{const start=localTime(Date.now()+this.clockOffset);d={seat:this.selected,booking_id:b?.id,plan_id:this.planChoices[0]?.value||"",customer_id:"",guest_name:b?.guest_name||"",guest_phone:b?this.data.customers.find(c=>c.id===b.customer_id)?.phone||"":"",note:"",tournament_id:b?.tournament_id||this.preselectEvent,fee_mode:"base",paid_now:false,payment_method:"cash",start_day:start.slice(0,10),start_hour:start.slice(11,13),start_minute:start.slice(14,16),end_day:start.slice(0,10),end_hour:start.slice(11,13),end_minute:start.slice(14,16)};break;}
      case "edit_guest":d={visit_id:current?.id,customer_id:current?.customer_id?String(current.customer_id):"",guest_name:current?.guest_name||"",guest_phone:current?.guest_phone||""};break;
      case "add_services":d={visit_id:current?.id};break;
      case "move_booking":d={booking_id:b?.id,seat:this.moveChoices[0]?.value||""};break;
      case "edit_session":{const a=localTime(current?.started_at),b=localTime(current?.ends_at);d={visit_id:current?.id,start_day:a.slice(0,10),start_hour:a.slice(11,13),start_minute:a.slice(14,16),end_day:b.slice(0,10),end_hour:b.slice(11,13),end_minute:b.slice(14,16),reason:""};break;}
      case "extend":d={visit_id:current?.id,plan_id:this.planChoices[0]?.value||""};break;
      case "add_service":d={visit_id:current?.id,product_id:row?.id||this.productChoices[0]?.value||"",quantity:1};break;
      case "void_line":d={visit_id:current?.id,line_id:row.id,reason:""};break;
      case "move":d={visit_id:current?.id,seat:this.moveChoices[0]?.value||""};break;
      case "record_catch":d={visit_id:current?.id,quantity:1,grams:"",species:"",note:""};break;
      case "void_catch":d={visit_id:current?.id,catch_id:row.id,reason:""};break;
      case "pay":d={visit_id:(row||current)?.id,amount:(row||current)?.balance,payment_method:"cash",note:""};break;
      case "release":d={visit_id:current?.id,confirm_unpaid:false};break;
      case "link_tournament":d={visit_id:current?.id,tournament_id:this.preselectEvent||this.eventChoices[0]?.value||"",fee_mode:"base",surcharge:""};break;
      case "checkout":d={visit_id:current?.id,expected_subtotal:current?.subtotal,discount:0,payment_method:"cash",note:""};break;
      case "cancel_visit":d={visit_id:current?.id,reason:""};break;
      case "save_program_finance":d={tournament_id:this.programId||row?.id,fee_mode:this.finance?.settings?.fee_mode||"base",surcharge:this.finance?.settings?.surcharge||"",budget:this.finance?.settings?.budget||0};break;
      case "link_history":d={visit_id:row?.id||"",tournament_id:this.programId,confirm_history:false};break;
      case "add_expense":d={name:row?.prefill?row.name:"",amount:"",tournament_id:row?.tournament_id||this.programId,category:row?.category||(row?"award":"other"),reference:row?.reference||"",credit_amount:0,visit_id:row?.id||"",payment_method:"cash",note:""};break;
      case "add_income":d={name:"",amount:"",tournament_id:this.programId,category:"sponsor",reference:"",payment_method:"cash",note:""};break;
      case "void_income":d={income_id:row.id,reason:""};break;
      case "void_expense":d={expense_id:row.id,reason:""};break;
      default:return;
    }
    this.cart={};this.serviceGroup="";this.advanced=false;this.manualEnd=false;this.reportAfterReceive=false;this.draft=d;this.form=form;
    requestAnimationFrame(()=>document.querySelector(".sm-form")?.scrollIntoView({block:"start",behavior:"smooth"}));
  }
  @action changeField(key,e){
    // Keep the native input node/caret and do not invalidate tracked state for
    // unchanged input (composition and duplicate events can emit the same value).
    if(this.locked||!this.form)return;
    const value=e.target.type==="checkbox"?e.target.checked:e.target.value;
    if(this.draft[key]===value)return;
    this.draft={...this.draft,[key]:value};
    if(this.form.op==="receive"&&["guest_name","guest_phone"].includes(key))this.draft={...this.draft,customer_id:""};
  }
  @action closeForm(){if(!this.locked)this.reset();}
  @action async saveAndReport(e){if(!e.currentTarget.closest("form")?.reportValidity())return;this.reportAfterReceive=true;await this.save(e);}
  @action async save(e){
    e.preventDefault();if(this.locked||!this.form)return;
    const op=this.form.op;
    if(op==="new_pond"){
      this.busy=true;this.error="";
      try{const r=await ajax(BASE+"/ponds.json",{type:"POST",data:this.draft});this.ponds=r.ponds;this.pondId=String(r.pond_id);this.tab="seats";this.selected=1;this.report=null;this.history=null;this.update(await ajax(this.path+".json"));this.reset();}
      catch(err){this.setError(err);}finally{this.busy=false;}return;
    }
    if(op==="add_expense"&&!window.confirm("Xác nhận tổng khoản chi "+money(this.draft.amount)+", trong đó cấn trừ "+money(this.draft.credit_amount)+"?"))return;
    if(op==="add_income"&&!window.confirm("Xác nhận đã thực nhận "+money(this.draft.amount)+"? Không ghi lại khoản tiền câu/dịch vụ đã thu."))return;
    if(["void_expense","void_income"].includes(op)&&!window.confirm("Hủy bản ghi sai (không phải giao dịch hoàn tiền thực tế)?"))return;
    if(op==="link_history"&&!this.draft.confirm_history){this.error="Cần xác nhận lượt thực sự tham gia chương trình.";return;}
    if(op==="pay"&&!window.confirm("Xác nhận đã thực thu "+money(this.draft.amount)+"? Khách vẫn giữ ô nếu đang câu."))return;
    if(op==="release"&&!window.confirm("Xác nhận trả ô? Các khoản chưa thu vẫn lưu trong công nợ."))return;
    if(op==="checkout"&&!window.confirm("Xác nhận đã thực thu "+this.checkoutTotal+" và trả ô? Hóa đơn đã thanh toán không sửa trực tiếp."))return;
    if(op==="cancel_visit"&&!window.confirm("Hủy toàn bộ lượt câu chưa thu tiền? Dữ liệu được giữ trong lịch sử."))return;
    let payload={...this.draft};
    if(this.showClock){payload.started_at=this.startValue;payload.ends_at=this.endValue;
      if(!(Date.parse(payload.ends_at+"+07:00")>Date.parse(payload.started_at+"+07:00"))){this.error="Giờ hết ca phải sau giờ nhận ô.";return;}}
    if(op==="edit_guest"&&String(this.visit?.customer_id||"")!==String(payload.customer_id||"")){
      if(!window.confirm("Đổi liên kết khách quen cho lượt này? Hóa đơn và công nợ đi theo lượt."))return;
      payload.confirm_customer_change=true;
    }
    if(op==="add_services"){if(this.cartEmpty)return;payload.items=this.cartItems;}
    if(this.embedded&&["receive","book","link_tournament"].includes(op))payload.tournament_id=this.programId;
    this.pending=makeRequest(op,payload,this.profile.revision,newKey());
    await this.sendPending();
  }
  @action async retry(){if(!this.busy&&this.pending)await this.sendPending();}
  async sendPending(){
    const request=this.pending;this.busy=true;this.error="";
    try{
      const response=await ajax(this.path+"/command.json",{type:"POST",data:request});
      this.update(response);this.history=null;
      if(["move","move_booking"].includes(request.operation))this.selected=Number(JSON.parse(request.payload).seat);
      this.pending=null;this.form=null;this.draft={};this.notice=operationNames[request.operation]+" thành công.";if(this.embedded)this.args.onChanged?.(this.selected);
      if(request.operation==="receive"&&this.reportAfterReceive){this.reportAfterReceive=false;requestAnimationFrame(()=>{if(!this.isDestroying)this.openCatch();});}
      if(this.tab==="reports"){try{await this.fetchReport();}catch(e){this.report=null;this.setError(e);}}
      if(this.tab==="finance"){try{await this.fetchFinance();}catch(e){this.finance=null;this.setError(e);}}
      if(this.tab==="seats"&&window.matchMedia("(max-width: 760px)").matches) requestAnimationFrame(()=>document.querySelector(".sm-seat-detail")?.scrollIntoView({block:"nearest",behavior:"smooth"}));
    }catch(e){
      const status=e?.jqXHR?.status??e?.status;
      this.setError(e);
      if(status>=400&&status<500){this.pending=null;if(status===403||status===404){this.data=null;this.report=null;this.finance=null;this.history=null;this.form=null;this.draft={};if(status===403)this.ponds=[];}}
      else{this.error+=" · Chưa rõ đã lưu hay chưa. Bấm Gửi lại cùng yêu cầu hoặc tải lại để kiểm tra.";}
    }finally{this.busy=false;}
  }

  get showSeats(){return this.tab==="seats";}
  get showServices(){return this.tab==="services";}
  get showCustomers(){return this.tab==="customers";}
  get showReports(){return this.tab==="reports";}
  get showSettings(){return this.tab==="settings";}
  get showFinance(){return this.tab==="finance";}
  get plans(){return this.data.plans.map(p=>({...p,priceLabel:money(p.price),durationLabel:duration(p.minutes)}));}

  <template>
    <section class="sm-shell {{if this.embedded "sm-embedded"}}">
      {{#unless this.embedded}}<header class="sm-header">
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
      {{/unless}}
      {{#if this.error}}<div class="sm-error" role="alert">{{this.error}}</div>{{/if}}
      {{#if this.notice}}<div class="sm-notice" role="status">{{this.notice}}</div>{{/if}}
      {{#if this.pending}}<div class="sm-alert"><button type="button" class="btn btn-primary" disabled={{this.busy}} {{on "click" this.retry}}>Gửi lại cùng yêu cầu</button></div>{{/if}}

      {{#if this.form}}
        <form class="sm-panel sm-form {{if this.showClock "sm-clock-form"}}" {{on "submit" this.save}}>
          <div class="sm-title"><h2>{{this.formTitle}}</h2><button type="button" class="btn" disabled={{this.locked}} {{on "click" this.closeForm}}>Đóng</button></div>
          {{#if this.showCheckout}}<div class="sm-checkout">Phải thu: <strong>{{this.checkoutTotal}}</strong></div>{{/if}}
          <fieldset disabled={{this.locked}}>
            {{#if this.compactCustomer}}
              <label>Tên khách (tùy chọn)<input value={{this.draft.guest_name}} maxlength="120" {{on "input" (fn this.changeField "guest_name")}} /></label>
              <label>SĐT (riêng tư)<input type="tel" value={{this.draft.guest_phone}} maxlength="40" {{on "input" (fn this.changeField "guest_phone")}} /></label>
              <div class="sm-wide"><small>Tên đã nhập sẽ hiển thị công khai trên giải đấu.</small>
              {{#if this.draft.customer_id}}<button class="btn btn-small" type="button" {{on "click" this.clearGuest}}>Bỏ chọn khách quen</button>{{/if}}
              {{#each this.guestSuggestions key="id" as |c|}}<button type="button" class="btn sm-full" {{on "click" (fn this.chooseGuest c)}}>{{c.name}} · {{c.phone}}</button>{{/each}}</div>
            {{/if}}
            {{#if this.servicePicker}}<div class="sm-wide sm-service-picker">
              <div class="sm-groups">{{#each this.serviceGroups key="value" as |g|}}<button type="button" class="btn {{if g.selected "sm-active"}}" {{on "click" (fn this.setGroup g.value)}}>{{g.label}}</button>{{/each}}</div>
              {{#each this.serviceProducts key="id" as |p|}}<div class="sm-row"><div><strong>{{p.name}}</strong><small>{{p.priceLabel}} / {{p.unit}}</small></div><button type="button" class="btn" disabled={{p.none}} {{on "click" (fn this.adjustProduct p.id -1)}}>−</button><b>{{p.quantity}}</b><button type="button" class="btn" {{on "click" (fn this.adjustProduct p.id 1)}}>+</button></div>{{else}}<p>Chưa có sản phẩm đang bán.</p>{{/each}}
              <div class="sm-total"><span>Tổng tiền dịch vụ</span><strong>{{this.cartTotal}}</strong></div>
            </div>{{/if}}
            {{#if this.showPicker}}<label>{{if this.productPicker "Tìm sản phẩm" "Tìm khách quen"}}<input type="search" value={{this.pickerQuery}} {{on "input" this.searchPicker}} /></label>{{/if}}
            {{#each this.fields key="key" as |f|}}
              {{#if f.isCheckbox}}
                <label class="sm-check" hidden={{f.hidden}}><input type="checkbox" data-sm-field={{f.name}} checked={{f.value}} {{on "change" (fn this.changeField f.name)}} />{{f.label}}</label>
              {{else}}
                <label hidden={{f.hidden}}>{{f.label}}
                  {{#if f.isSelect}}
                    <select data-sm-field={{f.name}} required={{unless f.hidden f.required}} value={{f.value}} {{on "change" (fn this.changeField f.name)}}>
                      {{#each f.options key="value" as |o|}}<option value={{o.value}} selected={{o.selected}}>{{o.label}}</option>{{/each}}
                    </select>
                  {{else if f.isTextarea}}
                    <textarea data-sm-field={{f.name}} rows="2" maxlength={{f.max}} value={{f.value}} {{on "input" (fn this.changeField f.name)}}></textarea>
                  {{else}}
                    <input data-sm-field={{f.name}} type={{f.type}} value={{f.value}} required={{unless f.hidden f.required}} min={{f.min}} max={{f.max}} maxlength={{f.max}} step="1" {{on "input" (fn this.changeField f.name)}} />
                  {{/if}}
                </label>
              {{/if}}
            {{/each}}
            {{#if this.isReceive}}<div class="sm-wide"><strong>Hết ca: {{this.endLabel}}</strong> <button type="button" class="btn btn-small" {{on "click" this.toggleEnd}}>{{if this.manualEnd "Tự tính" "Sửa giờ hết"}}</button><button type="button" class="btn btn-small" {{on "click" this.toggleAdvanced}}>Tùy chọn bổ sung</button></div>{{/if}}
          </fieldset>
          <button class="btn btn-primary sm-full" type="submit" disabled={{if this.servicePicker (if this.cartEmpty true this.locked) this.locked}}>{{if this.isReceive "Xác nhận nhận ô" "Xác nhận lưu"}}</button>
          {{#if this.isReceive}}{{#if this.embedded}}<button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" this.saveAndReport}}>Nhận ô &amp; báo cá</button>{{/if}}{{/if}}
        </form>
      {{/if}}

      {{#if this.data}}
        {{#if this.profile}}
          {{#unless this.embedded}}<div class="sm-kpis">
            <div><span>Đã thu hôm nay</span><strong>{{this.paid}}</strong></div>
            <div><span>Đang câu</span><strong>{{this.occupied}} / {{this.profile.seat_count}}</strong></div>
            <div><span>Chưa thu</span><strong>{{this.unpaid}}</strong></div>
            <div><span>Sắp / đã hết ca</span><strong>{{this.ending}} ô</strong></div>
          </div>
          <nav class="sm-nav" aria-label="Phân hệ">
            {{#each this.nav key="value" as |t|}}<button type="button" class="btn {{if t.active 'sm-active'}}" aria-pressed={{t.active}} disabled={{this.locked}} {{on "click" (fn this.changeTab t.value)}}>{{t.label}}</button>{{/each}}
          </nav>
          {{#if this.activeEvents.length}}<div class="sm-alert">Hồ có chương trình SORAE TRỰC TIẾP đang chạy/chờ tổng kết. Chọn chương trình khi nhận ô hoặc liên kết lượt đang câu. Ô giải cũ chưa liên kết vẫn độc lập.</div>{{/if}}
          {{/unless}}
          {{#if this.showSeats}}
            <div class="{{if this.embedded "sm-embedded-workspace" "sm-workspace"}}">
              {{#unless this.embedded}}<section class="sm-panel sm-grid-panel">
                <div class="sm-title"><h2>Sơ đồ ô câu</h2><span>{{this.bookingCount}} đặt trước</span></div>
                <div class="sm-legend"><span class="sm-free">Trống</span><span class="sm-occupied">Đang câu</span><span class="sm-ending">Sắp hết</span><span class="sm-late">Hết ca</span><span class="sm-reserved">Đặt trước</span></div>
                <div class="sm-seats">
                  {{#each this.seats key="number" as |s|}}
                    <button class={{s.css}} type="button" title={{s.label}} aria-label={{s.label}} aria-pressed={{s.selected}} disabled={{this.locked}}
                      {{on "click" (fn this.selectSeat s.number)}}><strong>{{s.number}}</strong>{{#if s.time}}<small>{{s.time}}</small>{{/if}}</button>
                  {{/each}}
                </div>
              </section>
              {{/unless}}
              <section class="sm-panel sm-seat-detail">
                <div class="sm-title"><h2>Ô {{this.selected}}</h2><span>{{this.current.label}}</span></div>
                {{#if this.visit}}
                  {{#unless this.currentProgramVisit}}<div class="sm-alert">Lượt đang liên kết chương trình khác. Không ghi cá hoặc thay đổi liên kết tại đây.</div>{{/unless}}
                  <div class="sm-person sm-row"><div><strong>{{if this.visit.guest_name this.visit.guest_name "Khách lẻ"}}</strong><small>{{this.visitPhone}}</small></div><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "edit_guest" null)}}>✎ Sửa</button></div>
                  <div class="sm-three"><div><small>Giờ nhận</small><b>{{this.visitStart}}</b></div><div><small>Hết ca</small><b>{{this.visitEnd}}</b></div><div><small>Cá đã lên</small><b>{{this.visit.fish_count}} con</b></div></div>
                  <div class="sm-actions sm-icons">
                    <button type="button" class="btn" disabled={{if this.currentProgramVisit this.locked true}} {{on "click" this.openCatch}}>🐟 Báo cá</button>
                    <button type="button" class="btn" disabled={{if this.currentProgramVisit this.locked true}} {{on "click" this.openCatch}}>⚖ Cân cá</button>
                    <button type="button" class="btn" disabled={{unless this.orderReady true this.locked}} {{on "click" (fn this.openForm "add_services" null)}}>🛒 Dịch vụ</button>
                    <button type="button" class="btn" disabled={{unless this.receiveReady true this.locked}} {{on "click" (fn this.openForm "extend" null)}}>◷ Nối ca</button>
                    <button type="button" class="btn" disabled={{unless this.canMoveVisit true (unless this.moveChoices.length true this.locked)}} {{on "click" (fn this.openForm "move" null)}}>⇄ Đổi ô</button>
                    <button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "edit_session" null)}}>✎ Sửa giờ</button>
                    <button type="button" class="btn" disabled={{unless this.hasBalance true this.locked}} {{on "click" (fn this.openForm "pay" null)}}>▣ Thanh toán</button>
                    <button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "release" null)}}>↪ Trả ô</button>
                    <button type="button" class="btn" {{on "click" this.toggleHistory}}>☷ Lịch sử</button>
                  </div>
                  {{#if this.canLink}}<button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "link_tournament" null)}}>Liên kết giải đang câu</button>{{/if}}
                  <div class="sm-bill sm-bill-v040">
                    <button type="button" class="btn sm-full sm-bill-toggle" aria-expanded={{this.billOpen}} {{on "click" this.toggleBill}}>Chi tiết hóa đơn {{if this.billOpen "▴" "▾"}}</button>
                    {{#if this.billOpen}}
                      <h4>Tiền ca câu</h4>
                      {{#each this.fishingLines key="id" as |l|}}<div class="sm-row {{if l.voided_at 'sm-void'}}"><div><strong>{{l.name}}</strong><small>{{l.quantity}} × {{l.unitLabel}} / {{l.unit}}</small></div><b>{{l.total}}</b></div>{{/each}}
                      <h4>Dịch vụ phát sinh</h4>
                      {{#each this.serviceLines key="id" as |l|}}<div class="sm-row {{if l.voided_at 'sm-void'}}"><div><strong>{{l.name}}</strong><small>{{l.quantity}} × {{l.unitLabel}} / {{l.unit}}{{#if l.voided_at}} · Đã hủy: {{l.void_reason}}{{/if}}</small></div><b>{{l.total}}</b>{{#if l.canVoid}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_line" l)}}>Hủy</button>{{/if}}</div>{{else}}<small>Chưa phát sinh dịch vụ.</small>{{/each}}
                      <div class="sm-row"><span>Tổng dịch vụ</span><b>{{this.service}}</b></div>
                    {{/if}}
                    <div class="sm-fin-summary">
                      <div class="sm-row sm-fin-total"><span>Tổng hóa đơn</span><b>{{this.selectedTotal}}</b></div>
                      <div class="sm-row sm-fin-paid"><span>Đã thu · {{this.paymentState}}</span><b>{{this.paidLabel}}</b></div>
                      <div class="sm-row sm-fin-credit"><span>Cấn trừ thưởng</span><b>{{this.awardCreditLabel}}</b></div>
                      {{#if this.visit.tournament_id}}<button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" this.visit)}}>Chi thưởng / cấn trừ</button>{{/if}}
                      <div class="sm-total {{if this.hasBalance "sm-due" "sm-settled"}}"><span>Còn phải thu</span><strong>{{this.balanceLabel}}</strong></div>
                    </div>
                    {{#if this.hasBalance}}<button type="button" class="btn btn-primary sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" null)}}>Khách thanh toán (giữ ô)</button>{{/if}}
                    <details><summary>Thao tác kết thúc lượt</summary><button type="button" class="btn btn-primary sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "checkout" null)}}>Thanh toán &amp; trả ô</button><button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "cancel_visit" null)}}>Hủy lượt chưa thu</button></details>
                  </div>
                  {{#if this.historyOpen}}
                    {{#each this.liveHistory key="id" as |r|}}<div class="sm-row"><span>{{r.public_angler}} · {{r.label}}</span></div>{{/each}}
                    {{#each this.visibleCatches key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><span>{{r.label}} {{r.species}}</span>{{#unless r.voided_at}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_catch" r)}}>Hủy</button>{{/unless}}</div>{{else}}<small>{{if this.visit.tournament_active "Cá của giải xem tại nhật ký giải đấu." "Chưa có cá."}}</small>{{/each}}
                  {{/if}}
                {{else}}
                  {{#if this.booking}}<p><strong>{{this.booking.guest_name}}</strong> · {{this.bookingTime}}</p><p>{{this.booking.note}}</p>{{/if}}
                  {{#if this.receiveReady}}
                    <button type="button" class="btn btn-primary sm-full" disabled={{unless this.receiveHere true this.locked}} {{on "click" (fn this.openForm "receive" null)}}>{{if this.booking "Khách đến – nhận ô" "Nhận ô"}}</button>
                  {{else}}<p>Chưa có ca câu đang bán. Vào Thiết lập để tạo giá ca.</p>{{/if}}
                  {{#if this.booking}}
                    {{#if this.moveChoices.length}}<button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "move_booking" null)}}>Đổi ô đặt</button>{{/if}}<button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" (fn this.openForm "cancel_booking" null)}}>Hủy đặt ô</button>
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
            <section class="sm-panel"><div class="sm-title"><h2>Thu chi theo ngày</h2><button class="btn" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "add_income" null)}}>+ Ghi thu khác</button><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" null)}}>+ Ghi chi hôm nay</button></div>
              {{#if this.debts.length}}<h3>Công nợ đã trả ô ({{this.data.debt_count}})</h3>{{#each this.debts key="id" as |v|}}<div class="sm-row"><div><strong>#{{v.id}} · Ô {{v.seat}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>{{v.time}}</small></div><b>{{v.balanceLabel}}</b><button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" v)}}>Thu nợ</button></div>{{/each}}{{/if}}
              <div class="sm-toolbar"><input type="date" aria-label="Ngày báo cáo" value={{this.day}} {{on "input" this.changeDay}} /><button type="button" class="btn" disabled={{this.locked}} {{on "click" this.loadReport}}>Xem báo cáo</button></div>
              {{#if this.report}}
                <a class="btn" href={{this.csvPath}} download>Xuất CSV cho Excel</a><p class="sm-muted">Ngày {{this.report.summary.date}} · giờ Việt Nam · cấn trừ phi tiền không thuộc dòng tiền; thu trừ chi không phải lợi nhuận kế toán.</p>
                <div class="sm-report-grid">{{#each this.reportSummary key="label" as |r|}}<div><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                <h3>Giao dịch thực thu ({{this.report.payment_total}})</h3>{{#each this.paymentRows key="id" as |r|}}<div class="sm-row"><div><strong>Lượt #{{r.visit_id}}</strong><small>{{r.time}} · {{r.methodLabel}} · {{r.note}}</small></div><b>{{r.amountLabel}}</b></div>{{else}}<p>Chưa ghi thu tiền.</p>{{/each}}
                <h3>Thu tài trợ / thu khác</h3>{{#each this.reportIncomes key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}}</strong><small>{{r.time}}</small></div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}<button class="btn btn-small" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "void_income" r)}}>Hủy</button>{{/unless}}</div>{{else}}<p>Chưa có khoản thu khác.</p>{{/each}}
                <h3>Hóa đơn / lượt đã đóng ({{this.report.total}})</h3>
                {{#each this.receipts key="id" as |r|}}<div class="sm-row"><div><strong>#{{r.id}} · Ô {{r.seat}} · {{if r.guest_name r.guest_name "Khách lẻ"}}</strong><small>{{r.time}} · {{r.statusLabel}}</small></div><b>{{r.paidLabel}}</b>{{#if r.hasDebt}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" r)}}>Thu nợ</button>{{/if}}<button type="button" class="btn btn-small" {{on "click" (fn this.toggleReceipt r.id)}}>Chi tiết</button></div>
                  {{#if r.opened}}<div class="sm-receipt"><p>Trước giảm: {{r.subtotalLabel}} · Giảm: {{r.discountLabel}} · Cấn trừ: {{r.creditLabel}}</p>{{#if r.payment_note}}<p>{{r.payment_note}}</p>{{/if}}{{#each r.lineRows key="id" as |l|}}<div class="sm-row {{if l.voided_at 'sm-void'}}"><span>{{l.quantity}} × {{l.name}}</span><b>{{l.total}}</b></div>{{/each}}</div>{{/if}}
                {{else}}<p>Chưa có hóa đơn ngày này.</p>{{/each}}
                <div class="sm-pager">{{#if this.receiptPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "receipt" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.page}}</span>{{#if this.receiptNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "receipt" 1)}}>Sau</button>{{/if}}</div>
                <h3>Chi phí ({{this.report.expense_total}})</h3>{{#each this.expenses key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}}</strong><small>{{r.time}} · {{r.note}} · thực chi {{r.cashLabel}} · cấn trừ {{r.creditLabel}}</small></div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_expense" r)}}>Hủy</button>{{/unless}}</div>{{else}}<p>Chưa ghi chi phí.</p>{{/each}}
                <div class="sm-pager">{{#if this.expensePrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "expense" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.expense_page}}</span>{{#if this.expenseNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "expense" 1)}}>Sau</button>{{/if}}</div>
                <details><summary>Nhật ký thao tác ({{this.report.audit_total}})</summary>{{#each this.audit key="id" as |r|}}<div class="sm-row"><div><strong>{{r.label}}</strong><small>{{r.time}} · Tài khoản ID {{r.actor_id}}</small><small>{{r.detail}}</small></div></div>{{/each}}<div class="sm-pager">{{#if this.auditPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "audit" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.audit_page}}</span>{{#if this.auditNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "audit" 1)}}>Sau</button>{{/if}}</div></details>
              {{/if}}
            </section>
          {{else if this.showFinance}}
            <section class="sm-panel sm-finance">
              <div class="sm-title"><h2>Đối soát tài chính</h2>
                <div class="sm-actions"><button class="btn btn-primary" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "add_income" null)}}>+ Ghi thu khác</button><button class="btn" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" null)}}>+ Ghi chi / thưởng</button></div>
              </div>
              <div class="sm-toolbar">
                <label class="sm-grow">Chọn chương trình<select value={{this.programId}} disabled={{this.locked}} {{on "change" this.selectProgram}}>{{#each this.selectedPrograms key="value" as |p|}}<option value={{p.value}} selected={{p.selected}}>{{p.label}}</option>{{/each}}</select></label>
                <label>Từ ngày<input type="date" value={{this.financeFrom}} disabled={{this.locked}} {{on "input" (fn this.financeDate "financeFrom")}} /></label>
                <label>Đến ngày<input type="date" value={{this.financeTo}} disabled={{this.locked}} {{on "input" (fn this.financeDate "financeTo")}} /></label>
                <button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" this.loadFinance}}>Xem đối soát</button>
              </div>
              <p class="sm-muted">Bỏ trống ngày: chương trình tính toàn thời gian, toàn hồ tính hôm nay. Phần hóa đơn và dư nợ luôn là số hiện tại của nhóm lượt đã chọn. Phần dòng tiền tính theo kỳ đã chọn.</p>
              {{#if this.finance}}
                <div class="sm-title"><h3>{{if this.selectedProgram this.selectedProgram.title "Toàn hồ"}}</h3><a class="btn" href={{this.financeExport}} download>Xuất CSV</a></div>
                {{#if this.hasProgram}}
                  <div class="sm-actions"><a class="btn" href={{this.programControlPath}}>Điều hành &amp; chấm giải</a><button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "save_program_finance" null)}}>Thiết lập phí / ngân sách</button><button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "link_history" null)}}>Gắn lượt đã trả ô</button></div>
                  <p>Nhật ký giải: {{this.finance.summary.unlinked_fish}} con chưa gắn lượt tài chính (không tự tạo hóa đơn).</p><p>Giá áp dụng cho lượt mới: {{this.financePolicy.feeLabel}} · Phụ phí {{this.financePolicy.surchargeLabel}} · Ngân sách {{this.financePolicy.budgetLabel}}</p>
                {{/if}}
                <div class="sm-report-grid">{{#each this.financeSummary key="label" as |r|}}<div><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                <h3>Hóa đơn / lượt câu ({{this.finance.summary.visits}})</h3>
                {{#each this.financeVisitRows key="id" as |v|}}<div class="sm-row"><div><strong>#{{v.id}} · Ô {{v.seat}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>{{v.stateLabel}} · Tổng {{v.totalLabel}} · Thu {{v.paidLabel}} · Cấn {{v.creditLabel}}</small></div><b>{{v.balanceLabel}}</b>
                  {{#if v.canPay}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" v)}}>Thu tiền</button>{{/if}}
                  {{#if v.tournament_id}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" v)}}>Thưởng / cấn</button>{{/if}}
                  {{#if v.canLinkHistory}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "link_history" v)}}>Gắn giải</button>{{/if}}
                </div>{{else}}<p>Chưa có lượt câu liên kết.</p>{{/each}}
                <div class="sm-pager">{{#if this.financePagePrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "visit" -1)}}>Trước</button>{{/if}}<span>Trang lượt {{this.finance.page}}</span>{{#if this.financePageNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "visit" 1)}}>Sau</button>{{/if}}</div>
                <h3>Thu tiền lượt ({{this.finance.summary.payment_count}})</h3>
                {{#each this.financePayments key="id" as |r|}}<div class="sm-row"><div><strong>Lượt #{{r.visit_id}}</strong><small>{{r.time}} · {{r.methodLabel}}</small></div><b>{{r.amountLabel}}</b></div>{{else}}<p>Chưa có giao dịch thực thu.</p>{{/each}}
                <h3>Tài trợ / thu khác ({{this.finance.summary.income_count}})</h3>
                {{#each this.financeIncomes key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}}</strong><small>{{r.time}} · {{r.methodLabel}} · {{r.reference}}</small></div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_income" r)}}>Hủy</button>{{/unless}}</div>{{else}}<p>Chưa có.</p>{{/each}}
                <h3>Chi phí / chi thưởng ({{this.finance.summary.expense_count}})</h3>
                {{#each this.financeExpenses key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}} · {{r.categoryLabel}}</strong><small>{{r.time}} · {{r.reference}} · Tiền {{r.cashLabel}} · Cấn {{r.creditLabel}}</small></div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}<button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "void_expense" r)}}>Hủy</button>{{/unless}}</div>{{else}}<p>Chưa có.</p>{{/each}}
                <div class="sm-pager">{{#if this.ledgerPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "ledger" -1)}}>Trước</button>{{/if}}<span>Trang giao dịch {{this.finance.ledger_page}}</span>{{#if this.ledgerNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "ledger" 1)}}>Sau</button>{{/if}}</div>
              {{/if}}
            </section>
          {{else if this.showSettings}}
            <section class="sm-panel"><div class="sm-title"><h2>Thiết lập hồ</h2><button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.openForm "configure" null)}}>Sửa</button></div>
              <p>{{this.data.pond.name}} · {{this.data.pond.address}}</p><p>{{this.profile.seat_count}} ô · nhắc trước {{this.profile.warning_minutes}} phút</p>
              <div class="sm-title"><h3>Giá ca câu & nối ca</h3><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "save_plan" null)}}>+ Ca câu</button></div>
              {{#each this.plans key="id" as |p|}}<div class="sm-row"><div><strong>{{p.name}}</strong><small>{{p.durationLabel}} · {{if p.active "Đang bán" "Ngừng bán"}}</small></div><b>{{p.priceLabel}}</b><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.openForm "save_plan" p)}}>Sửa</button></div>{{else}}<p>Tạo các ca theo quy định của hồ. Giá và thời lượng do chủ hồ quyết định.</p>{{/each}}
            </section>
          {{else}}
            <section class="sm-panel"><h2>Giải đấu & sự kiện cùng hồ</h2><p>Tạo và điều hành chương trình của hồ. Khách truy cập đường dẫn công khai chỉ xem kết quả. Dữ liệu thanh toán và khách quen không công khai.</p>
              {{#each this.liveEvents key="id" as |t|}}<div class="sm-row"><div><strong>{{t.title}}</strong><small>{{t.time}} · {{t.stateLabel}}</small></div><a class="btn" href={{t.financePath}}>Thu chi</a><a class="btn btn-primary" href={{t.path}}>Điều hành</a></div>{{else}}<p>Chưa có chương trình liên kết.</p>{{/each}}{{#if this.integrationReady}}<a class="btn btn-primary" href={{this.managerEventsPath}}>+ Tạo / điều hành giải đấu</a>{{else}}<p>Cập nhật SORAE TRỰC TIẾP v0.1.27 để tạo giải trong Manager.</p>{{/if}}
            </section>
          {{/if}}
        {{else}}
          <section class="sm-panel"><h2>{{this.data.pond.name}}</h2><p>Hồ đã có trong Sorae. Kích hoạt quản lý hằng ngày để dùng bảng giá và dữ liệu riêng.</p><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" this.activate}}>Kích hoạt quản lý</button></section>
        {{/if}}
      {{else}}
        <section class="sm-panel"><h2>Chọn hồ câu</h2><p>Dùng hồ đã có từ SORAE TRỰC TIẾP hoặc tạo cơ sở mới. Mỗi hồ có dữ liệu quản lý độc lập.</p></section>
      {{/if}}
      {{#if this.catchItem}}{{#if this.liveWeighComponent}}<this.liveWeighComponent @item={{this.catchItem}} @managerPondId={{this.pondId}} @initialSeat={{this.selected}} @onlyWeigh={{true}} @onWeighClose={{this.closeCatch}} />{{/if}}{{/if}}
    </section>
  </template>

}
