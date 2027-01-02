import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { on } from "@ember/modifier";
import { fn } from "@ember/helper";
import { ajax } from "discourse/lib/ajax";
import { clock } from "../lib/manager-format";
import { billingAmount, billingTotal, billingMoney, money, localDate, stamp, duration, seatRows, activeCatalog, formField as field, makeRequest } from "../lib/manager-format";

const BASE="/quan-ly-ho-cau";
const tabs=[["seats","Điều hành"],["services","Dịch vụ"],["customers","Khách quen"],["reports","Thu chi"],["finance","Đối soát"],["settings","Thiết lập"],["live","Giải đấu"],["fish","Quản lý cá"],["business","Thống kê"],["inventory","Theo dõi cá"]];
const navStyles={seats:["⚙","teal"],services:["🛒","blue"],customers:["👥","purple"],reports:["↕","green"],finance:["▣","amber"],settings:["⚙","gray"],live:["🏆","amber"],fish:["🐟","teal"],business:["▥","purple"],inventory:["◉","blue"]};
const moduleGroups=[["Điều hành",["booking","bulk","close","catch","extend","move","edit_session","reward"]],["Dịch vụ & khách hàng",["services","customers","debt"]],["Tài chính & chương trình",["reports","finance","live","business"]],["Cá & tồn hồ",["fish","inventory","flip","ring","overview"]]];
const fishGroups=[["black","Trắm đen"],["carp","Cá chép"],["grass","Trắm cỏ"],["other","Loại khác"]];
const inferGroup=n=>/tram den/.test(normalize(n))?"black":/chep/.test(normalize(n))?"carp":/tram co/.test(normalize(n))?"grass":"other";
const planColors=["blue","green","amber","purple","teal","gray"];
const kgValue=g=>g==null||g===""?"":Number(g)/1000;
const kgGrams=v=>String(v??"").trim()===""?"":(/^\d{1,6}(?:[.,]\d{1,3})?$/.test(String(v))?Math.round(Number(String(v).replace(",","."))*1000):"invalid");
function moneyInput0411(value){return value==null||value===""?"":String(value).replace(/,/g,"").replace(/^0+(?=\d)/,"").replace(/\B(?=(\d{3})+(?!\d))/g,",");}
function editMoney0411(node,previous){
  const raw=node.value, at=node.selectionStart??raw.length;
  const clean=raw.replace(/[,\s]/g,"");
  if(!/^\d{0,15}$/.test(clean)){node.value=moneyInput0411(previous);return null;}
  const digits=clean.replace(/^0+(?=\d)/,"");
  const right=raw.slice(at).replace(/[^0-9]/g,"").length,fmt=moneyInput0411(digits);
  node.value=fmt;let pos=fmt.length,n=right;
  while(pos>0&&n>0){pos--;if(/\d/.test(fmt[pos]))n--;}
  if(pos>0&&fmt[pos-1]===","&&raw[at-1]!==",")pos--;
  try{node.setSelectionRange(pos,pos);}catch{}
  return digits;
}
const payments=[{value:"cash",label:"Tiền mặt"},{value:"transfer",label:"Chuyển khoản"},{value:"other",label:"Khác"}];
const operationNames={receive_seats_batch:"Nhận ô hàng loạt",save_seat_locks:"Lưu ô khóa",configure:"Thiết lập hồ",save_category:"Lưu nhóm dịch vụ",save_product:"Lưu dịch vụ",save_plan:"Lưu ca câu",save_customer:"Lưu khách quen",book:"Đặt ô",move_booking:"Đổi ô đặt trước",edit_session:"Sửa giờ ca",edit_guest:"Sửa cần thủ",add_services:"Thêm dịch vụ",cancel_booking:"Hủy đặt ô",receive:"Nhận ô",extend:"Nối ca",add_service:"Thêm dịch vụ",void_line:"Hủy dòng dịch vụ",move:"Đổi ô",record_catch:"Báo cá / cân cá",void_catch:"Hủy báo cá",checkout:"Thanh toán và trả ô",pay:"Thu tiền",release:"Trả ô",link_tournament:"Liên kết giải đấu",cancel_visit:"Hủy lượt câu",add_expense:"Ghi chi phí",void_expense:"Hủy chi phí",save_program_finance:"Thiết lập phí giải & ngân sách",add_income:"Ghi thu khác",void_income:"Hủy thu khác",link_history:"Đối soát lượt đã trả ô",new_pond:"Tạo hồ câu"};
Object.assign(operationNames,{rename_pond:"Sửa thông tin hồ",archive_pond:"Lưu trữ hồ",restore_pond:"Khôi phục hồ",book_calendar:"Đặt ô theo lịch",batch_release:"Trả ô hàng loạt",release_unpaid:"Trả ô chưa thanh toán",batch_pay:"Thanh toán hóa đơn",close_day:"Chốt sổ cuối ngày",customer_debt_pay:"Thu công nợ",customer_debt_adjust:"Điều chỉnh công nợ",save_fish_type:"Bảng giá cá",fish_document:"Lập phiếu cá",fish_settlement:"Thanh toán phiếu cá"});
Object.assign(operationNames,{save_fish_group:"Sửa nhóm cá",delete_fish_group:"Xóa nhóm cá",order_fish_group:"Sắp xếp nhóm cá",delete_fish_catalog:"Xóa / ngừng loại cá",delete_plan:"Xóa / ngừng ca",delete_plan_group:"Xóa nhóm ca",ring_stock:"Điều chỉnh tồn khuyên",delete_reward_rule:"Xóa / ngừng bảng thưởng",save_quick_visibility:"Hiển thị nút",save_fish_catalog:"Danh mục loại cá",save_plan_group:"Nhóm ca câu",order_plan:"Sắp xếp ca"});
operationNames.edit_catch="Đính chính báo cá";
operationNames.grant_visit_reward="Tặng Rung / Quà";
Object.assign(operationNames,{save_modules:"Bật / tắt chức năng",order_modules:"Sắp xếp",save_layout:"Hiển thị & sắp xếp",save_overview_mode:"Chế độ tổng quan",save_member:"Chia sẻ quản lý",remove_member:"Thu hồi quyền",inventory_type:"Thiết lập tồn theo loại cá",inventory_reconcile:"Đối soát tồn",inventory_stock:"Bồi cá / điều chuyển / hao hụt",managed_catch:"Báo cá theo loại",resolve_fish:"Xử lý cá chờ",void_managed_catch:"Hủy báo cá",save_reward_rule:"Thiết lập bảng thưởng",claim_reward:"Ghi nhận lật vợt / khuyên",settle_reward:"Trao thưởng / cấn trừ",void_reward:"Hủy thưởng chưa trao"});
Object.assign(operationNames,{quick_reward:"Ghi lật vợt / khuyên",save_dashboard:"Thiết lập tổng quan",delete_customer:"Xóa / lưu trữ khách"});
const moduleLabels={services:"Dịch vụ",customers:"Khách quen",reports:"Thu chi",finance:"Đối soát",live:"Giải đấu",fish:"Thu mua / bán / phiếu cá",business:"Thống kê",booking:"Đặt ô trước",bulk:"Trả ô hàng loạt",close:"Chốt sổ",catch:"Báo / cân cá",extend:"Nối ca",move:"Đổi ô",edit_session:"Sửa giờ",reward:"Rung / quà đột xuất",debt:"Điều chỉnh công nợ",inventory:"Tồn cá & bồi cá",flip:"Lật vợt",ring:"Khuyên",overview:"Diễn biến cá (lịch sử luôn xem được)"};
const quickLabels={report:"🐟 Báo cá",weigh:"⚖ Cân cá",service:"🛒 Dịch vụ",extend:"◷ Nối ca",move:"⇄ Đổi ô",edit:"✎ Sửa giờ",pay:"▣ Thanh toán",release:"↪ Trả ô",buy:"Thu mua cá",sell:"Bán lẻ cá",history:"☷ Lịch sử",reward:"🎁 Tặng Rung / Quà",flip:"Lật vợt",ring:"Khuyên"};
const quickIcons={report:"🐟",weigh:"⚖",service:"🛒",extend:"◷",move:"⇄",edit:"✎",pay:"▣",release:"↪",buy:"↓",sell:"↑",history:"☷",reward:"🎁",flip:"↻",ring:"◇"};
const navCore=["seats","settings"],quickCore=["pay","release","history"];
const quickText=id=>quickLabels[id]?.replace(/^(?:🐟|⚖|🛒|◷|⇄|✎|▣|↪|☷|🎁) /u,"");
const quickModule={report:"catch",weigh:"catch",service:"services",extend:"extend",move:"move",edit:"edit_session",buy:"fish",sell:"fish",reward:"reward",flip:"flip",ring:"ring"};
const quickTone={report:"blue",weigh:"blue",service:"amber",extend:"purple",move:"purple",edit:"gray",pay:"green",release:"amber",buy:"teal",sell:"teal",history:"blue",reward:"purple",flip:"teal",ring:"purple"};
const quickOp={service:"add_services",extend:"extend",move:"move",edit:"edit_session",pay:"pay",release:"release",reward:"grant_visit_reward"};
const outcomeLabels={reported:"Đã báo cá",pending:"Chờ xử lý",release:"Thả lại hồ",keep:"Cần thủ mang về",flip:"Lật vợt · thả lại hồ",void:"Đã hủy",buy_trang:"Thu mua vào tráng",buy_lake:"Thu mua thả hồ"};
const stockLabels={reconcile:"Đối soát",stock:"Bồi cá ngoài",transfer:"Bồi từ tráng",loss:"Hao hụt hồ",catch:"Báo cá",resolve:"Xử lý cá",void_catch:"Hủy báo cá",document_stock:"Bồi cá",document_buy:"Thu mua",document_sell:"Bán cá",document_adjust:"Điều chỉnh phiếu cá"};
const unitsLabel=(n,u)=>n==null?"Chưa xác định":u==="head"?Number(n).toLocaleString("vi-VN")+" con":(Number(n)/1000).toLocaleString("vi-VN")+" kg";

const fishLabels={stock:"Bồi cá",buy:"Thu mua cá",sell:"Bán cá",adjust:"Điều chỉnh tồn",retail:"Bán lẻ",wholesale:"Bán thị trường",trang:"Nhốt tráng",lake:"Thả hồ",loss:"Hao hụt",count_up:"Tăng tồn",count_down:"Giảm tồn"};
const normalizeClock432=value=>{const raw=String(value??"").trim();let m=raw.match(/^(\d{1,2}):(\d{1,2})$/);if(!m){if(/^\d{1,2}$/.test(raw))m=[raw,raw,"0"];else if(/^\d{3,4}$/.test(raw))m=[raw,raw.slice(0,-2),raw.slice(-2)];}if(!m||Number(m[1])>23||Number(m[2])>59)return "";return m[1].padStart(2,"0")+":"+m[2].padStart(2,"0");};
const choice=(value,label)=>({value:String(value),label});
const expenseKinds=[["other","Chi khác"],["stock","Nhập vật tư / dịch vụ"],["fish","Cá thả"],["labor","Nhân công"],["utilities","Điện nước"],["event","Tổ chức chương trình"],["award","Tiền thưởng giải"],["rung","Rung"],["gift","WinWin / quà"]].map(([v,l])=>choice(v,l));
const incomeKinds=[choice("sponsor","Tài trợ"),choice("other","Thu khác (không phải thu tiền lượt)")];
// Short calendar dates retain the full ISO year in the request. Resolve near the original date.
const normalizeShortDay = raw => /^\d{3,4}$/.test(raw)?raw.slice(0,2)+"/"+raw.slice(2):raw;
const shortDay = value => /^\d{4}-\d{2}-\d{2}$/.test(value||"") ? value.slice(5).split("-").reverse().join("/") : String(value||"");
function resolveShortDay(raw,anchor) {
  const m=String(raw).match(/^(\d{2})\/(\d{2})$/);
  if(!m)return null;
  const day=Number(m[1]),month=Number(m[2]),year=Number(anchor.slice(0,4)),ref=Date.parse(anchor.slice(0,10)+"T12:00:00Z");
  if(!Number.isFinite(ref)||month<1||month>12||day<1||day>31)return null;
  const pad=n=>String(n).padStart(2,"0");
  const candidates=[year,year-1,year+1].map(y=>({value:y+"-"+pad(month)+"-"+pad(day),ms:Date.UTC(y,month-1,day,12)})).sort((a,b)=>Math.abs(a.ms-ref)-Math.abs(b.ms-ref));
  const best=candidates[0];return new Date(best.ms).toISOString().slice(0,10)===best.value?best.value:null;
}
const localTime=(d)=>{if(!d)return "";const pieces=Object.fromEntries(new Intl.DateTimeFormat("en-CA",{timeZone:"Asia/Ho_Chi_Minh",year:"numeric",month:"2-digit",day:"2-digit",hour:"2-digit",minute:"2-digit",hourCycle:"h23"}).formatToParts(new Date(d)).map(p=>[p.type,p.value]));return pieces.year+"-"+pieces.month+"-"+pieces.day+"T"+pieces.hour+":"+pieces.minute;};
const normalize=s=>String(s||"").toLocaleLowerCase("vi-VN").normalize("NFD").replace(/[\u0300-\u036f]/g,"").replace(/đ/g,"d");
const matches=(q,...values)=>normalize(values.join(" ")).includes(normalize(q));
const groupTone=(c)=>{const n=normalize(c?.name);return /moi|cam/.test(n)?"amber":/nuoc|do uong|bia/.test(n)?"blue":/do an|thuc an|com/.test(n)?"green":/khac/.test(n)?"gray":["teal","purple","blue","green"][Math.abs(Number(c?.id)||0)%4];};
const groupIcon=c=>{const n=normalize(c?.name);return /moi|cam/.test(n)?"🌾":/nuoc|do uong|bia/.test(n)?"🥤":/do an|thuc an|com/.test(n)?"🍽":"▦";};
const productIcon=(p,c)=>{const n=normalize(p.name);return /nuoc|sting|coca|tra |cafe|bia/.test(n)?"🥤":/cam|moi|giun/.test(n)?"🌾":/com|mi |bun|pho|banh/.test(n)?"🍽":groupIcon(c);};
const rewardMethods=[choice("cash","Trao tiền mặt"),choice("transfer","Chuyển khoản"),choice("offset","Cấn trừ vào tiền câu")];
const methodLabel=(m)=>({cash:"Tiền mặt",transfer:"Chuyển khoản",other:"Khác",offset:"Cấn trừ",invoice:"Cộng hóa đơn"})[m]||"";
const imageLinks=(r,path)=>(r.image_ids||[]).map(id=>({id,url:path+"/images/"+id}));
const actorLabel=r=>r.actor?"@"+r.actor:r.actor_id?"ID "+r.actor_id:"Không lưu người giao dịch";
const fishTone=n=>({black:"purple",carp:"blue",grass:"green",other:"gray"})[inferGroup(n)];
const auditLabels={visit_id:"Lượt câu",previous_visit_id:"Lượt trước",seat:"Ô",reported_seat:"Ô báo cá",guest:"Cần thủ",reported_guest:"Cần thủ",guest_name:"Tên khách",catch_id:"Mã báo cá",quantity:"Số lượng",grams:"Trọng lượng",species:"Loại cá",fish_type_id:"Mã loại cá",occurred_at:"Giờ thực tế",started_at:"Bắt đầu",ends_at:"Hết ca",closed_at:"Trả ô",reason:"Lý do",note:"Ghi chú",amount:"Số tiền",cash_amount:"Thực chi",credit:"Cấn trừ",paid:"Đã trả",balance:"Còn phải thu/trả",remaining:"Còn phải trả",price:"Đơn giá",unit_price:"Đơn giá",total:"Tổng tiền",subtotal:"Tổng hóa đơn",discount:"Giảm giá",prior_debt_received:"Thu nợ cũ",restored_debt:"Khôi phục nợ",before:"Trước",after:"Sau",from:"Từ",to:"Đến",name:"Tên",kind:"Loại",status:"Trạng thái",outcome:"Xử lý cá",method:"Hình thức",payment_method:"Hình thức",reward_claim_id:"Mã thưởng",expense_id:"Mã chi",income_id:"Mã thu",line_id:"Mã dịch vụ",lines:"Dòng dịch vụ",allocations:"Phân bổ",released:"Các lượt trả ô",customer_id:"Mã khách",tournament_id:"Mã giải",booking_id:"Mã đặt ô",movement_id:"Mã biến động",gift:"Quà",gift_delivered:"Đã trao quà",enabled:"Bật",active:"Hoạt động",units:"Số lượng theo đơn vị",lake_delta:"Biến động hồ",trang_delta:"Biến động tráng"};
const auditMoney=new Set(["amount","cash_amount","credit","paid","balance","remaining","price","unit_price","total","subtotal","discount","prior_debt_received","restored_debt","credit_amount","paid_amount","award_credit","deposit_amount","cash_settled","offset_amount","invoice_amount","cost","surcharge","budget"]);
const auditValue=(k,v)=>{if(v==null||v==="")return "—";if(typeof v==="boolean")return v?"Có":"Không";if(auditMoney.has(k)&&Number.isFinite(Number(v)))return money(v);if(k==="grams"&&Number.isFinite(Number(v)))return Number(v)/1000+" kg";if(typeof v==="string"&&/^\d{4}-\d{2}-\d{2}T/.test(v)&&Number.isFinite(Date.parse(v)))return stamp(v);if(typeof v==="string")return methodLabel(v)||outcomeLabels[v]||({open:"Đang câu",released:"Đã trả ô",paid:"Đã tất toán",cancelled:"Đã hủy",rung:"Rung",flip:"Lật vợt",ring:"Khuyên",gift:"Quà",head:"Con",gram:"Kg"})[v]||v;return String(v);};
const auditDetail=(obj,depth=0)=>{if(depth>3)return "Xem dữ liệu gốc trong hệ thống";if(Array.isArray(obj))return obj.map(v=>v&&typeof v==="object"?auditDetail(v,depth+1):auditValue("",v)).join(" / ");return Object.entries(obj||{}).filter(([k])=>!["image_ids","fingerprint","request_key"].includes(k)).map(([k,v])=>(auditLabels[k]||k.replaceAll("_"," "))+": "+(v&&typeof v==="object"?auditDetail(v,depth+1):auditValue(k,v))).join(" · ");};
const auditView=(r,path)=>({...r,label:operationNames[r.operation]||"Thao tác "+r.operation,time:stamp(r.created_at),day:localTime(r.created_at).slice(0,10),actorLabel:actorLabel(r),detail:auditDetail(r.details),tone:"sm-tone-"+(/catch|fish|inventory/.test(r.operation)?"teal":/reward|rung/.test(r.operation)?"purple":/void|cancel|expense/.test(r.operation)?"red":/pay|income/.test(r.operation)?"green":"blue"),images:(r.details?.image_ids||[]).map(id=>({id,url:path+"/images/"+id}))});
const metricTone=label=>/còn|nợ|phải thu|phải trả|cọc/i.test(label)?"sm-tone-amber":/thưởng|quà|cấn|giảm/i.test(label)?"sm-tone-purple":/thực chi|chi phí/i.test(label)?"sm-tone-red":/thu trừ chi|chênh lệch/i.test(label)?"sm-tone-blue":/thực thu|thu từ|tiền mặt|chuyển khoản|thu khác/i.test(label)?"sm-tone-green":/cá|dịch vụ/i.test(label)?"sm-tone-teal":"sm-tone-blue";
const barRows=(rows,key)=>{const max=Math.max(0,...rows.map(r=>Number(r[key])||0));return rows.map(r=>({...r,bar:max?Math.max(0,Math.min(100,Number(r[key])/max*100)):0}));};
const newKey=()=>{
  if(globalThis.crypto.randomUUID)return globalThis.crypto.randomUUID();
  const bytes=globalThis.crypto.getRandomValues(new Uint8Array(16));
  bytes[6]=(bytes[6]&15)|64;bytes[8]=(bytes[8]&63)|128;
  const hex=Array.from(bytes,b=>b.toString(16).padStart(2,"0")).join("");
  return [hex.slice(0,8),hex.slice(8,12),hex.slice(12,16),hex.slice(16,20),hex.slice(20)].join("-");
};

export default class SoraeManager extends Component {
  @tracked settingsTab="pond";
  @tracked layoutSection="nav";
  @tracked overviewOverride=null;
  @tracked headerMenu=false;
  @tracked lastSyncedAt=0;
  @tracked syncFailed=false;
  @tracked pondAdmin=false;
  @tracked pondManagementOpen=false;
  @tracked showArchivedPonds=false;
  @tracked showHiddenPonds=false;
  @tracked pondSearch="";
  @tracked pondFilter="all";
  @action togglePondManagement(){this.headerMenu=false;this.pondManagementOpen=!this.pondManagementOpen;}
  @action toggleArchivedPonds(){this.showArchivedPonds=!this.showArchivedPonds;this.headerMenu=false;}
  @action toggleHiddenPonds(){this.showHiddenPonds=!this.showHiddenPonds;this.headerMenu=false;}
  @action searchPonds(e){this.pondSearch=e.target.value;}
  @action filterPonds(e){this.pondFilter=e.target.value;}
  get managedPonds(){return this.ponds.filter(p=>p.can_manage&&matches(this.pondSearch,p.name,p.owner_username)&&
    (this.pondFilter==="all"||(this.pondFilter==="active"&&!p.archived_at&&!p.hidden_from_picker)||(this.pondFilter==="archived"&&p.archived_at)||(this.pondFilter==="hidden"&&p.hidden_from_picker))).map(p=>({...p,expiry:p.purge_at?stamp(p.purge_at):"",state:p.archived_at?"Lưu trữ":p.hidden_from_picker?"Ẩn":"Hoạt động"}));}
  @action async viewManagedPond(row){if(this.locked)return;await this.choosePond({target:{value:String(row.id)}});if(!this.error)this.pondManagementOpen=false;}
  @action async pondLifecycle(row,operation){
    if(this.locked||this.form)return;
    let confirmation="";
    if(operation==="archive"&&!window.confirm("Lưu trữ "+row.name+"? Toàn bộ dữ liệu và hồ sẽ bị xóa vĩnh viễn sau 15 ngày nếu không khôi phục."))return;
    if(operation==="reset"||operation==="purge"){
      const scope=operation==="purge"?"XÓA HOÀN TOÀN HỒ":"XÓA TOÀN BỘ DỮ LIỆU (giữ hồ và thiết lập)";
      confirmation=window.prompt(scope+" — "+row.name+". Hóa đơn, khách, cá, công nợ, giải đấu và lịch sử sẽ mất vĩnh viễn. Nhập chính xác tên hồ:");
      if(confirmation!==row.name)return;
      if(!window.confirm("Xác nhận lần cuối: "+scope+" #"+row.id+" · "+row.name+"? Không thể hoàn tác."))return;
    }
    this.busy=true;this.error="";this.notice="";
    try{
      const r=await ajax(BASE+"/ponds/"+row.id+"/lifecycle.json",{type:"POST",data:{operation,confirmation}});
      this.ponds=r.ponds;this.defaultPond=String(r.default_pond_id||"");
      if(String(row.id)===String(this.pondId)){
        this.reset();this.clearBillBoard();this.resetInv();this.business=null;this.report=null;this.finance=null;this.history=null;this.fishHistoryData=null;this.programId="";
        if(operation==="purge"){this.data=null;this.pondId="";this.rememberPond(null);}
        else{this.update(await ajax(this.path+".json"));this.tab="seats";}
      }
      this.notice="Đã cập nhật hồ: "+row.name;
    }catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @tracked defaultPond="";
  @tracked proofImages=[];
  @tracked imageBusy=false;
  @tracked fishLogOpen=false;
  @tracked fishLogAll=false;
  @tracked fishLogSpecies="";
  @tracked fishLogDay="";
  @tracked fishLogSeat="";
  @tracked fishLogWeighed="";
  @tracked fishLogData=null;
  @tracked fishLogLoading=false;
  @tracked fishLogError="";
  fishLogSeq=0;
  @tracked seatHistory=null;
  @tracked historyScope="current";
  @tracked historyVisitId=null;
  @tracked historySeat=0;
  @tracked seatHistoryFrom="";
  @tracked seatHistoryTo="";
  @tracked fishHistoryData=null;
  @tracked fishHistoryQuery="";
  @tracked fishHistoryKind="";
  @tracked fishHistoryStatus="";
  @tracked showArchivedCustomers=false;
  @tracked fishHistoryFrom=localDate();
  @tracked fishHistoryTo=localDate();

  get defaultPondLabel(){return this.defaultPond===this.pondId?"☆ Bỏ mặc định":"★ Đặt hồ mặc định";}
  get shortcutPath(){return BASE+"?pond_id="+encodeURIComponent(this.pondId);}
  @action async setDefaultPond(){
    if(this.locked||!this.pondId)return;
    this.busy=true;this.headerMenu=false;
    try{const x=await ajax(BASE+"/default-pond.json",{type:"POST",data:{pond_id:this.defaultPond===this.pondId?"":this.pondId}});this.defaultPond=String(x.default_pond_id||"");this.notice="Đã lưu hồ mặc định cho tài khoản.";}catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action async shortcut(){
    this.headerMenu=false;
    const url=new URL(this.shortcutPath,window.location.origin).href;
    try {if(navigator.share){await navigator.share({title:this.data.pond.name,url});return;}}catch(e){if(e.name==="AbortError")return;}
    try{await navigator.clipboard.writeText(url);this.notice="Đã sao chép đường dẫn. Mở đường dẫn rồi chọn Thêm vào màn hình chính / Tạo lối tắt, đặt tên "+this.data.pond.name+".";}
    catch{this.notice="Mở "+url+" và dùng menu trình duyệt để tạo lối tắt tên "+this.data.pond.name+".";}
  }
  get ringPhotoForm(){return this.form?.op==="save_reward_rule"&&this.draft.kind==="ring";}
  get proofForm(){return !this.limitedStaff&&(this.ringPhotoForm||["receive","pay","checkout","batch_pay","release","release_unpaid","batch_release","book_calendar","cancel_booking","extend","void_line","add_income","add_expense","void_income","void_expense","customer_debt_pay","customer_debt_adjust","fish_document","fish_settlement","inventory_stock","grant_visit_reward","claim_reward","settle_reward","quick_reward","close_day","save_customer","edit_catch","record_catch","managed_catch"].includes(this.form?.op));}
  get avatarForm(){return this.form?.op==="save_customer";}
  @action async chooseProof(e){
    const key=this.form?.key,files=Array.from(e.target.files||[]),limit=(this.avatarForm||this.ringPhotoForm)?1:3;
    if(!files.length)return;
    if(files.length+this.proofImages.length>limit){this.error="Tối đa "+limit+" ảnh.";e.target.value="";return;}
    this.imageBusy=true;this.error="";
    try{
      const rows=[];
      for(const file of files){
        if(!file.type.startsWith("image/")||file.size>5*1024*1024)throw new Error("Chọn ảnh tối đa 5 MB.");
        const bitmap=await createImageBitmap(file);
        const canvas=document.createElement("canvas"),scale=Math.min(1,(this.avatarForm?400:1200)/Math.max(bitmap.width,bitmap.height));
        canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
        const ctx=canvas.getContext("2d");ctx.fillStyle="#fff";ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);bitmap.close();
        let url=canvas.toDataURL("image/jpeg",0.76);
        if(url.length>220000)url=canvas.toDataURL("image/jpeg",0.45);
        if(url.length>220000){const small=document.createElement("canvas");small.width=Math.max(1,Math.round(canvas.width*0.65));small.height=Math.max(1,Math.round(canvas.height*0.65));small.getContext("2d").drawImage(canvas,0,0,small.width,small.height);url=small.toDataURL("image/jpeg",0.42);}
        if(url.length>220000)throw new Error("Ảnh sau nén vẫn quá lớn.");
        rows.push({key:newKey(),url,data:url.split(",")[1]});
      }
      if(this.form?.key===key)this.proofImages=[...this.proofImages,...rows];
    }catch(err){this.setError(err);}finally{this.imageBusy=false;e.target.value="";}
  }
  @action removeProof(id){this.proofImages=this.proofImages.filter(x=>x.key!==id);}
  get ringSample(){const id=this.rewardRules.find(r=>String(r.id)===String(this.draft.id))?.sample_image_id;return id?this.path+"/images/"+id:null;}
  get currentAvatar(){const id=this.data?.customers?.find(c=>String(c.id)===String(this.draft.id))?.avatar_id;return id?this.path+"/images/"+id:null;}
  @action async deleteCustomer(c){if(!this.isOwner||this.locked||!window.confirm("Xóa khách chưa có lịch sử; khách có lịch sử sẽ được lưu trữ. Tiếp tục?"))return;this.extensionCommand("delete_customer",{customer_id:c.id});}
  @action toggleArchivedCustomers(e){this.showArchivedCustomers=e.target.checked;}
  @action shiftTime(which,delta){
    const value=which==="end"?this.endValue:this.draft.occurred_at;
    const ms=which==="now"?this.now:Date.parse(value+"+07:00")+delta*60000;
    if(!Number.isFinite(ms))return;
    const t=localTime(ms);
    if(which==="end")this.draft={...this.draft,end_day:t.slice(0,10),end_hour:t.slice(11,13),end_minute:t.slice(14,16),...(this.isClockEdit&&this.compact0410?{end_clock0410:t.slice(11,16)}:{})};
    else {this.draft={...this.draft,occurred_at:t,confirmed:false};if(this.quickReward)this.refreshRewardOptions();}
  }
  get editDuration(){if(this.isClockEdit&&this.compact0410&&!this.validEditClock0410)return "Giờ không hợp lệ";return duration((Date.parse(this.endValue+"+07:00")-Date.parse(this.startValue+"+07:00"))/60000);}
  @action catchDate(e){this.draft={...this.draft,occurred_at:e.target.value+"T"+(this.draft.occurred_at?.slice(11,16)||"00:00"),confirmed:false};if(this.quickReward)this.refreshRewardOptions();}
  @action catchClock(e){this.draft={...this.draft,occurred_at:(this.draft.occurred_at?.slice(0,10)||localTime(this.now).slice(0,10))+"T"+e.target.value,confirmed:false};if(this.quickReward)this.refreshRewardOptions();}
  get catchDay(){return this.draft.occurred_at?.slice(0,10)||"";}
  get catchHour(){return this.draft.occurred_at?.slice(11,16)||"";}
  get editingCatch(){return this.form?.op==="edit_catch";}
  get timedCatch(){return ["record_catch","managed_catch","quick_reward","edit_catch"].includes(this.form?.op);}
  get fishLogToday(){return this.extension.daily_log?.day||localDate(new Date(this.now));}
  get fishLogDate(){return this.fishLogDay||this.fishLogToday;}
  get fishLogIsToday(){return this.fishLogDate===this.fishLogToday;}
  get fishLogFiltered(){return !!(this.fishLogSpecies||this.fishLogSeat||this.fishLogWeighed||!this.fishLogIsToday);}
  get fishLogSource(){return this.fishLogData||(this.fishLogIsToday&&!this.fishLogSeat&&!this.fishLogWeighed?this.extension.daily_log:null)||{};}
  get fishLogCount(){return this.extension.daily_log?.fish_count??this.extension.daily_log?.total??0;}
  get fishLogTitle(){return this.fishLogIsToday?"Hôm nay · "+this.fishLogDate:this.fishLogDate;}
  get fishLogMetrics(){const d=this.fishLogSource;return [{label:"Số cá",value:d.fish_count??0},{label:"Khối lượng đã ghi",value:((d.grams||0)/1000).toLocaleString("vi-VN")+" kg"},{label:"Ô lên cá",value:d.seats??0},{label:"Chưa cân",value:(d.unweighed??0)+" con"}];}
  get fishLogPage(){return this.fishLogData?.page||1;}
  get fishLogMore(){return this.fishLogPage*50<(this.fishLogSource.total||0);}
  get fishLogPrev(){return this.fishLogPage>1;}
  get fishLogDisplayMore(){return !this.fishLogAll&&((this.fishLogSource.rows||[]).length>5||this.fishLogMore);}
  resetFishLog(){this.fishLogSeq++;this.fishLogOpen=false;this.fishLogAll=false;this.fishLogSpecies="";this.fishLogDay="";this.fishLogSeat="";this.fishLogWeighed="";this.fishLogData=null;this.fishLogLoading=false;this.fishLogError="";}
  async loadCatchLog(page=1,refresh=false){
    if(this.limitedStaff||!this.pondId||!["0.4.17","0.4.19","0.4.20","0.4.21","0.4.22"].includes(this.extension.release))return;
    const seq=++this.fishLogSeq,pond=this.pondId;
    if(!refresh){this.fishLogData=null;this.fishLogLoading=true;this.fishLogError="";}
    try{const d=await ajax(this.path+"/catch-log.json",{data:{day:this.fishLogDate,seat:this.fishLogSeat,species:this.fishLogSpecies,weighed:this.fishLogWeighed,page}});
      if(!this.isDestroying&&seq===this.fishLogSeq&&this.pondId===pond&&!this.limitedStaff){this.fishLogData=d;this.fishLogError="";}
    }catch(e){if(seq===this.fishLogSeq)this.fishLogError=e?.jqXHR?.responseJSON?.errors?.join(" · ")||e?.message||"Không tải được lịch sử. Thử lại.";}
    finally{if(seq===this.fishLogSeq)this.fishLogLoading=false;}
  }
  @action showFishLog(){this.fishLogOpen=!this.fishLogOpen;if(this.fishLogOpen&&this.fishLogFiltered)void this.loadCatchLog(1);}
  @action toggleFishLogAll(){this.fishLogAll=!this.fishLogAll;if(!this.fishLogAll&&this.fishLogPage>1)void this.loadCatchLog(1);}
  @action setFishLogSpecies(e){this.chooseLogFish(e.target.value);}
  @action chooseLogFish(value){this.fishLogSpecies=value;this.fishLogAll=false;void this.loadCatchLog(1);}
  @action setFishLogFilter(key,e){this[key]=e.target.value;this.fishLogAll=false;if(key==="fishLogDay"){this.fishLogSpecies="";}void this.loadCatchLog(1);}
  @action resetFishLogFilters(){this.fishLogDay="";this.fishLogSeat="";this.fishLogSpecies="";this.fishLogWeighed="";this.fishLogAll=false;void this.loadCatchLog(1);}
  @action fishLogPageStep(delta){this.fishLogAll=true;void this.loadCatchLog(this.fishLogPage+delta);}
  @action retryCatchLog(){void this.loadCatchLog(this.fishLogPage);}
  get canEditFishLog(){return !this.archived&&this.moduleOn("catch")&&(this.isOwner||this.extension.permissions?.includes("full_read")&&this.extension.permissions?.includes("record_catch"));}
  get fishLogTiles(){const rows=this.fishLogSource.groups||[];return [{name:"Tất cả",value:"",quantity:rows.reduce((n,r)=>n+Number(r.quantity),0),tone:"sm-tone-blue",active:!this.fishLogSpecies},...rows.map(r=>({...r,value:r.name,tone:"sm-tone-"+fishTone(r.name),active:r.name===this.fishLogSpecies}))];}
  get fishLogOptions(){return [choice("","Mọi loại cá"),...Array.from(new Set((this.fishLogSource.groups||[]).map(r=>r.name))).map(x=>choice(x,x))];}
  @tracked compactExpanded={};
  @action toggleCompact(key){this.compactExpanded={...this.compactExpanded,[key]:!this.compactExpanded[key]};}
  compactPreview(key,rows){const expanded=Boolean(this.compactExpanded[key]);return {rows:expanded?rows:rows.slice(0,5),more:rows.length>5,expanded};}
  get historySeatRowsPreview(){return this.compactPreview("historySeatRows",this.historySeatRows);}
  get visitHistoryRowsPreview(){return this.compactPreview("visitHistoryRows",this.visitHistoryRows);}
  get reportPayments049Preview(){return this.compactPreview("reportPayments049",this.reportPayments049);}
  get reportIncomes049Preview(){return this.compactPreview("reportIncomes049",this.reportIncomes049);}
  get reportExpenses049Preview(){return this.compactPreview("reportExpenses049",this.reportExpenses049);}
  get reportReceipts049Preview(){return this.compactPreview("reportReceipts049",this.reportReceipts049);}
  @tracked financeVisitFilter="all";
  @action setFinanceVisitFilter(e){this.financeVisitFilter=e.target.value;this.compactExpanded={...this.compactExpanded,financeVisitRows:false};}
  get financeVisitRowsPreview(){const f=this.financeVisitFilter;return this.compactPreview("financeVisitRows",this.financeVisitRows.filter(v=>f==="all"||(f==="due"&&v.canPay)||(f==="active"&&v.status==="open")||(f==="paid"&&v.status==="paid")||(f==="reward"&&v.tournament_id)));}
  get financePaymentsPreview(){return this.compactPreview("financePayments",this.financePayments);}
  get financeIncomesPreview(){return this.compactPreview("financeIncomes",this.financeIncomes);}
  get financeExpensesPreview(){return this.compactPreview("financeExpenses",this.financeExpenses);}
  get fishDocumentsPreview(){return this.compactPreview("fishDocuments",this.fishDocuments);}
  get businessServiceBarsPreview(){return this.compactPreview("businessServiceBars",this.businessServiceBars);}
  get businessSeatBarsPreview(){return this.compactPreview("businessSeatBars",this.businessSeatBars);}
  get fishLogRows(){const rows=(this.fishLogSource.rows||[]).filter(r=>!this.fishLogSpecies||(r.species||"Chưa ghi loại")===this.fishLogSpecies);
    return (this.fishLogAll?rows:rows.slice(0,5)).map(r=>({...r,images:[...imageLinks(r,this.path),...(r.photo_url?[{id:"live-photo",url:r.photo_url}]:[])],time:clock(r.at),name:r.species||"Chưa ghi loại",tone:"sm-tone-"+fishTone(r.species),label:r.grams!=null?(r.grams/1000)+" kg":"Chưa cân",status:outcomeLabels[r.outcome]||"Đã báo cá",journalLink:r.tournament_slug?"/giai-dau/"+encodeURIComponent(r.tournament_slug):null,tournamentName:r.tournament_title||(r.source==="live"?"Giải đấu":null)}));}
  @action openLogSeat(row){if(this.locked||this.form)return;const current=this.data?.visits?.find(v=>v.id===row.visit_id);this.selectSeat(current?.seat||row.seat);if(!current&&!this.embedded){this.historyOpen=true;this.historySeat=row.seat;this.historyScope="all";this.historyVisitId=row.visit_id;this.visitHistoryFilter="all";this.seatHistory=null;if(row.visit_id)this.fetchVisitHistory(1);else this.fetchSeatHistory(1);}}
  get dashboardGroups(){
    const f=this.extension.dashboard_finance||{},t=this.extension.today||{},seats=this.seats;
    const m=(label,value,icon,tone)=>({label,value,icon,tone:"sm-tone-"+tone});
    const cash=f.methods?.find(x=>x.method==="cash"),transfer=f.methods?.find(x=>x.method==="transfer");
    const groups={operations:{label:"Tình hình ô câu",rows:[m("Ô trống",seats.filter(x=>x.state==="free").length,"◻","gray"),m("Đặt trước",this.bookingCount,"▣","blue"),m("Sắp hết",seats.filter(x=>x.state==="ending").length,"◷","amber"),m("Hết ca",seats.filter(x=>x.state==="late").length,"!","red"),m("Lượt khách hôm nay",this.extension.today_visits||0,"👥","purple"),m("Công suất",Math.round(100*this.occupied/(this.profile?.seat_count||1))+"%","▥","teal")]},
    finance:{label:"Tài chính hôm nay",rows:[m("Thực chi",money(f.cash_expense),"↗","red"),m("Thu trừ chi",money(f.cash_net),"↕","blue"),m("Tiền mặt đã thu",money(cash?.received),"▣","green"),m("Chuyển khoản đã thu",money(transfer?.received),"▣","blue"),m("Nợ lượt đã trả",money((f.closed_due||0)+(f.manual_due||0)),"◷","amber"),m("Còn phải trả cá / thưởng",money((f.fish_payable||0)+(f.reward_payable||0)),"!","red")]},
    fish:{label:"Tình hình cá hôm nay",rows:[m("Tổng đầu cá ghi nhận",(t.catches||[]).reduce((n,x)=>n+(x.fish_count||0),0),"🐟","teal"),...(this.showFlip?[m("Lật vợt",(t.catches||[]).filter(x=>x.outcome==="flip").reduce((n,x)=>n+(x.fish_count||0),0),"↻","teal")]:[]),...(this.showRing?[m("Khuyên đã ghi",t.ring_claims||0,"◇","purple")]:[]),...this.todayFish.map(x=>m(x.name+" · "+x.label,x.quantityLabel,"🐟","blue"))]},
    alerts:{label:"Cần xử lý",rows:[m("Sắp / hết ca",this.ending+" ô","◷","amber"),m("Còn thu hóa đơn",money(f.active_due),"▣","amber"),m("Quà chờ trao",this.extension.gift_pending||0,"🎁","purple")]}};
    return (this.extension.dashboard_order||["operations","finance","fish","alerts"]).filter(x=>!this.extension.dashboard_hidden?.includes(x)&&groups[x]).map(x=>({id:x,...groups[x]}));
  }
  get dashboardSettings(){return (this.extension.dashboard_order||["operations","finance","fish","alerts"]).map((id,i)=>({id,index:i+1,label:{operations:"Ô câu",finance:"Tài chính",fish:"Cá",alerts:"Cảnh báo"}[id],hidden:this.extension.dashboard_hidden?.includes(id)}));}
  @action dashboardToggle(id){const hidden=this.extension.dashboard_hidden||[];this.extensionCommand("save_dashboard",{order:this.dashboardSettings.map(x=>x.id),hidden:hidden.includes(id)?hidden.filter(x=>x!==id):[...hidden,id]});}
  @action dashboardMove(id,delta){const order=this.dashboardSettings.map(x=>x.id),i=order.indexOf(id),j=i+delta;if(j<0||j>=order.length)return;[order[i],order[j]]=[order[j],order[i]];this.extensionCommand("save_dashboard",{order,hidden:this.extension.dashboard_hidden||[]});}
  get financeMethods(){return (this.finance?.summary?.methods||[]).map(x=>({...x,label:methodLabel(x.method),inLabel:money(x.received),outLabel:money(x.spent),netLabel:money(x.net)}));}
  @action financePeriod(days){const today=localTime(this.now).slice(0,10);this.financeTo=days===0?localTime(this.now-86400000).slice(0,10):today;this.financeFrom=days===-1?today.slice(0,8)+"01":days===0?this.financeTo:localTime(this.now-(days-1)*86400000).slice(0,10);this.loadFinance();}
  get cashCount(){const row=this.closingPreview?.cash?.methods?.find(x=>x.method==="cash");if(!row||this.draft.opening_cash===""||this.draft.actual_cash==="")return null;const expected=Number(this.draft.opening_cash)+row.net;return {expected:money(expected),variance:money(Number(this.draft.actual_cash)-expected)};}
  get quickReward(){return this.form?.op==="quick_reward";}
  @tracked matchingRewardRules=[];
  @tracked rewardOptionsState="";
  rewardOptionsSeq=0;
  get quickRewardChoices(){return [choice("","— Chọn bảng thưởng —"),...this.matchingRewardRules.map(r=>choice(r.id,r.name+" · "+money(r.amount)+(r.schedule?.price_unit==="kg"?"/kg":"")+(r.gift_name?" · "+r.gift_name:"")+(r.fish_type_id?"":" · Dùng chung")))];}
  async refreshRewardOptions(){
    const f=this.form,d=this.draft,seq=++this.rewardOptionsSeq;
    this.matchingRewardRules=[];this.rewardOptionsState="";if(f?.op!=="quick_reward"||!d.fish_type_id||!d.occurred_at)return;
    if(this.visit?.tournament_active&&!String(d.catch_id).startsWith("live:")){this.rewardOptionsState="Chọn cá đã báo trong giải trước khi chọn thưởng.";return;}
    this.rewardOptionsState="Đang tìm bảng giá…";
    try{const r=await ajax(this.path+"/reward-options.json",{data:{visit_id:d.visit_id,kind:d.kind,fish_type_id:d.fish_type_id,catch_id:String(d.catch_id).startsWith("live:")?undefined:d.catch_id||undefined,live_weighing_id:String(d.catch_id).startsWith("live:")?String(d.catch_id).slice(5):undefined,occurred_at:d.occurred_at}});
      if(seq!==this.rewardOptionsSeq||this.form?.key!==f.key)return;
      this.matchingRewardRules=r.rules||[];this.rewardOptionsState=this.matchingRewardRules.length?"":"Không có bảng giá hợp lệ cho loại cá và thời điểm này.";
      const selected=this.matchingRewardRules.find(x=>String(x.id)===String(this.draft.reward_rule_id));
      this.draft={...this.draft,reward_rule_id:selected?String(selected.id):this.matchingRewardRules.length===1?String(this.matchingRewardRules[0].id):"",confirmed:false};
    }catch(e){if(seq===this.rewardOptionsSeq&&this.form?.key===f.key){this.rewardOptionsState="Không tải được bảng giá. Đổi loại cá hoặc giờ để thử lại.";this.draft={...this.draft,reward_rule_id:"",confirmed:false};}}
  }
  get rewardSourceCatches(){return this.visit?.tournament_active?(this.visit.live_catches||[]):(this.visit?.catches||[]).filter(c=>!c.voided_at);}
  get rewardCatchChoices(){return [choice("",this.visit?.tournament_active?"— Chọn cá đã báo trong giải —":"Cá mới lên (chưa báo)"),...this.rewardSourceCatches.map(c=>choice(c.id,(c.species||"Chưa ghi loại")+" · "+c.quantity+" con"+(c.grams!=null?" · "+(c.grams/1000).toLocaleString("vi-VN")+" kg":"")+(c.occurred_at?" · "+clock(c.occurred_at):"")+" · #"+c.id))];}
  get quickRewardRule(){return (["0.4.8","0.4.9","0.4.9.1","0.4.10","0.4.11","0.4.12","0.4.13","0.4.14","0.4.15","0.4.16","0.4.17","0.4.19","0.4.20","0.4.21","0.4.22"].includes(this.extension.release)?this.matchingRewardRules:(this.extension.rules||[])).find(r=>String(r.id)===String(this.draft.reward_rule_id));}
  get quickRewardAmount(){const rule=this.quickRewardRule;if(!rule)return 0;if(this.draft.override_price!=="")return Number(this.draft.override_price)||0;
    const c=this.rewardSourceCatches.find(x=>String(x.id)===String(this.draft.catch_id));const q=this.draft.kind==="ring"?Number(this.draft.reward_quantity||1):c?.quantity||Number(this.draft.quantity||1);
    return rule.schedule?.price_unit==="kg"?Math.round(rule.amount*(Number(String(this.draft.grams||"").replace(",","."))||((c?.grams||0)/1000))):rule.amount*q;}
  get quickRewardSummary(){const a=this.quickRewardAmount,credit=this.draft.method==="offset"?Math.min(a,Math.max(0,this.visit?.balance||0)):0;return {total:money(a),credit:money(credit),remaining:money(this.draft.method==="cash"||this.draft.method==="transfer"?0:a-credit)};}
  get quickPayout0410(){const a=this.quickRewardAmount,credit=this.draft.method==="offset"?Math.min(a,Math.max(0,this.visit?.balance||0)):0;return {payout:money(a-credit),afterDue:money(Math.max(0,(this.visit?.balance||0)-credit)),hasPayout:a>credit};}
  @action fishHistoryFilter(key,e){this[key]=e.target.value;}
  @action async fishHistoryLoad(page=1){if(this.locked)return;const pond=this.pondId;this.busy=true;try{const x=await ajax(this.path+"/fish-history.json",{data:{from:this.fishHistoryFrom,to:this.fishHistoryTo,q:this.fishHistoryQuery,kind:this.fishHistoryKind,status:this.fishHistoryStatus,page}});if(pond===this.pondId)this.fishHistoryData=x;}catch(e){this.setError(e);}finally{this.busy=false;}}
  @action fishHistoryPage(delta){this.fishHistoryLoad(Math.max(1,(this.fishHistoryData?.page||1)+delta));}
  get fishHistoryPrev(){return this.fishHistoryData?.page>1;}
  get fishHistoryNext(){return this.fishHistoryData&&this.fishHistoryData.page*50<this.fishHistoryData.total;}
  get fishHistoryRows(){return this.fishDocRows(this.fishHistoryData?.documents);}

  dragLayout=null;
  get recentKey(){const id=this.args.model?.user_id;return id==null?null:"sorae-manager:recent-pond:"+id;}
  recentPond(){try{return this.recentKey?window.localStorage.getItem(this.recentKey):null;}catch{return null;}}
  rememberPond(id){if(this.embedded||!this.recentKey)return;try{if(id)window.localStorage.setItem(this.recentKey,String(id));else window.localStorage.removeItem(this.recentKey);}catch{}}
  get overviewMode(){return ["auto","always","compact"].includes(this.extension.overview_mode)?this.extension.overview_mode:"auto";}
  get overviewOpen(){return this.overviewOverride??(this.overviewMode==="always");}
  get overviewModes(){return [["auto","4 ô mặc định; mở rộng khi cần"],["always","Luôn mở"],["compact","Luôn thu gọn"]].map(([id,label])=>({id,label,selected:id===this.overviewMode}));}
  @action toggleOverview(){this.overviewOverride=!this.overviewOpen;}
  @action setOverview(e){this.overviewOverride=null;this.extensionCommand("save_overview_mode",{mode:e.target.value});}
  get headerSyncLabel(){if(!this.pondId)return "Chọn hồ";if(this.syncFailed||(!this.data&&this.error))return "Mất kết nối";if(this.busy)return "Đang xử lý";if(this.pending)return "Chờ gửi lại";if(!this.lastSyncedAt)return "Đang tải";const ticks=this.now;return (ticks&&Date.now()-this.lastSyncedAt>35000?"Cập nhật ":"✓ ")+clock(this.lastSyncedAt);}
  @action toggleHeaderMenu(){this.headerMenu=!this.headerMenu;}
  @action headerAction(op){this.headerMenu=false;if(op==="refresh")return this.refresh();this.openForm("new_pond",null);}

  @tracked moduleQuery="";
  @tracked liveQuery="";
  @tracked liveStatus="";
  @tracked liveSort="new";
  @tracked livePage=1;
  @tracked planQuery="";
  @tracked planStatus="";
  @tracked planGroupFilter="all";
  @tracked invHistory=null;
  @tracked invFrom=localDate();
  @tracked invTo=localDate();
  @tracked invFish="";
  @tracked debtOnly=false;
  @tracked bulkIds=[];
  @tracked billBoard=null;
  @tracked billYesterday0410=false;
  @action toggleBillYesterday0410(){this.billYesterday0410=!this.billYesterday0410;if(!this.billYesterday0410){const hidden=new Set(this.billRows.filter(v=>v.dayGroup0410==="yesterday").map(v=>v.id));this.billIds=this.billIds.filter(id=>!hidden.has(id));if([...hidden].some(id=>String(id)===String(this.billDetailId)))this.clearBillDetail();}}
  get billPeriod0410(){return this.billFilter==="debt"||this.billAppliedQuery?"all":"recent";}
  get billPeriodLabel0410(){return !this.billBoard?.today?"Máy chủ chưa hỗ trợ lọc ngày; vẫn hiển thị toàn bộ hóa đơn.":this.billPeriod0410==="all"?"Đang xem cả các ngày cũ theo bộ lọc.":"Hóa đơn hôm nay, hôm qua và ô còn đang câu. Lọc Công nợ hoặc tìm kiếm để xem các ngày cũ.";}
  get billGroups0410(){
    const rows=this.billRows;if(!this.billBoard?.today)return [{id:"legacy",label:"Hóa đơn",rows,visible:true}].filter(g=>g.rows.length);const groups=[["today","Hôm nay"],["older_open","Ô đang câu từ ngày trước"],["yesterday","Hôm qua"],["older","Hóa đơn cũ / công nợ"]];
    return groups.map(([id,label])=>({id,label,rows:rows.filter(v=>v.dayGroup0410===id),visible:id!=="yesterday"||this.billYesterday0410||this.billPeriod0410==="all",isYesterday:id==="yesterday"&&this.billPeriod0410==="recent"})).filter(g=>g.rows.length);
  }
  get billVisible0410(){return this.billGroups0410.filter(g=>g.visible).flatMap(g=>g.rows);}

  @tracked billFilter="active";
  @tracked billQuery="";
  @tracked billIds=[];
  @tracked billDetail=null;
  @tracked billDetailId=null;
  @tracked billDetailLoading=false;
  @tracked billDetailError="";
  @tracked billLoading=false;
  @tracked billError="";
  @tracked payRows=[];
  billSeq=0;
  billDetailSeq=0;
  billPond="";
  billAppliedQuery="";
  billRequestedRevision=null;
  @tracked fishRows=[];
  fishSeq=0;
  @tracked selectedCalendar=null;
  @tracked business=null;
  @tracked bizFrom=localDate();
  @tracked bizTo=localDate();
  @tracked bizActor="";
  @tracked bizOperation="";
  @tracked bookingDay="";
  @tracked ponds=[];
  @tracked data=null;
  @tracked pondId="";
  @tracked tab="seats";
  @tracked selected=1;
  @tracked unifiedPicker=""; @tracked unifiedIds=[]; @tracked unifiedRange=0; @tracked unifiedEvent=""; @tracked unifiedPlan=""; @tracked unifiedDay=""; @tracked unifiedClock=""; @tracked unifiedManual=""; @tracked unifiedExpanded=false; @tracked unifiedNames={}; @tracked unifiedNamesOpen=false; @tracked rankExpanded=false;
  @tracked eventAdminModel=null; @tracked eventAdminId=null; @tracked eventCardOpen=false; @tracked rankEventId=""; @tracked rankData=null; @tracked rankMode="seat"; @tracked rankAll=false; rankSeq=0;
  get eventAdminComponent(){return globalThis[Symbol.for("vn.sorae.component.sorae-event-admin-shared")];}
  get canUnified(){return this.isOwner&&!this.archived&&!this.embedded;}
  get lockPicker(){return this.unifiedPicker==="lock";}
  get runningReceiveEvents(){return this.liveEvents.filter(t=>t.mode==="live"&&t.status==="running"&&this.eventOpen(t));}
  get unifiedEventVisible(){return this.lockPicker||this.runningReceiveEvents.length>0;}
  defaultRunningEvent(events){return events.find(t=>String(t.id)===String(this.rankEventId))||events[0];}
  get unifiedNameRows(){return this.unifiedIds.map(n=>({n,name:this.unifiedNames[n]||""}));}
  get unifiedNamedCount(){return this.unifiedNameRows.filter(r=>r.name.trim()).length;}
  @action toggleUnifiedNames(){this.unifiedNamesOpen=!this.unifiedNamesOpen;}
  @action setUnifiedName(n,e){this.unifiedNames={...this.unifiedNames,[n]:e.target.value};}
  @action toggleRankExpanded(){this.rankExpanded=!this.rankExpanded;}
  @action normalizeReceiveClock(key,e){const value=normalizeClock432(e.target.value);if(value)this.changeField(key,{target:{type:"text",value}});}
  @action normalizeUnifiedClock(){const v=normalizeClock432(this.unifiedClock);if(v)this.unifiedClock=v;}
  get unifiedSaveLabel(){return this.lockPicker?"Lưu thiết lập khóa ô":this.unifiedEvent?"🏆 Nhận ô thi đấu":"🎣 Nhận ô câu thường";}
  get unifiedShortDay(){return shortDay(this.unifiedDay);}
  @action unifiedShortChange(e){const raw=normalizeShortDay(e.target.value);this.unifiedDay=resolveShortDay(raw,this.unifiedAnchor||localTime(this.now))||raw;}
  get unifiedEventChoices(){return [{value:"",label:this.lockPicker?"Khóa toàn hồ":"Câu thường"},...this.liveEvents.filter(t=>t.mode==="live"&&(this.lockPicker?t.competition&&["open","running"].includes(t.status):t.status==="running"&&this.eventOpen(t))).map(t=>({value:String(t.id),label:this.lockPicker?t.title:"🏆 "+t.title}))].map(o=>({...o,selected:o.value===this.unifiedEvent}));}
  get unifiedSelectedEvent(){return this.liveEvents.find(t=>String(t.id)===this.unifiedEvent);}
  get unifiedPlanRow(){return this.activePlans.find(p=>String(p.id)===this.unifiedPlan);}
  get unifiedTotal(){return money((this.unifiedPlanRow?.price||0)*this.unifiedIds.length);}
  get unifiedEnd(){const ms=Date.parse(this.unifiedDay+"T"+normalizeClock432(this.unifiedClock)+"+07:00");return Number.isFinite(ms)&&this.unifiedPlanRow?this.shortEndLabel(localTime(ms+this.unifiedPlanRow.minutes*60000),this.unifiedDay):"—";}
  get unifiedValid(){return !this.locked&&(this.lockPicker||this.unifiedIds.length>0&&this.unifiedPlanRow&&normalizeClock432(this.unifiedClock)&&(!this.unifiedEvent||this.runningReceiveEvents.some(t=>String(t.id)===this.unifiedEvent))&&/^\d{4}-\d{2}-\d{2}$/.test(this.unifiedDay));}
  get unifiedBaseRows(){const ev=this.unifiedSelectedEvent,locked=this.data?.locked_seats||[],booked=new Set([...(this.data?.bookings||[]),...(this.data?.calendar_bookings||[])].map(b=>b.seat));return this.seats.filter(s=>!ev||s.number<=ev.capacity).map(s=>{const checked=this.unifiedIds.includes(s.number);const excluded=(ev?.excluded_seats||[]).includes(s.number);const blocked=this.lockPicker?(!checked&&(!!s.visit||booked.has(s.number)||ev&&((this.data?.protected_seats||[]).includes(s.number)))):s.state!=="free"||booked.has(s.number)||locked.includes(s.number)||excluded;return {...s,checked,blocked,css:"sm-seat sm-"+s.state+(checked?" sm-bulk-selected"+(!this.lockPicker&&this.unifiedEvent?" sm432-selected-match":""):"")};});}
  get unifiedRows(){return this.unifiedBaseRows.filter(s=>Math.floor((s.number-1)/40)===this.unifiedRange);}
  get unifiedGroups(){const cap=this.unifiedSelectedEvent?.capacity||this.profile?.seat_count||0;return Array.from({length:Math.ceil(cap/40)},(_,i)=>({i,label:(i*40+1)+"–"+Math.min((i+1)*40,cap),active:i===this.unifiedRange}));}
  get unifiedChips(){return this.unifiedExpanded?this.unifiedIds:this.unifiedIds.slice(0,10);}
  get unifiedHidden(){return Math.max(0,this.unifiedIds.length-10);}
  @action openUnified(kind){if(!this.canUnified||this.locked||this.form)return;this.unifiedPicker=kind;this.unifiedEvent=kind==="receive"?String(this.defaultRunningEvent(this.runningReceiveEvents)?.id||""):"";this.unifiedPlan=String(this.activePlans[0]?.id||"");const time=localTime(this.now);this.unifiedDay=time.slice(0,10);this.unifiedAnchor=this.unifiedDay;this.unifiedClock=time.slice(11);this.unifiedRange=0;this.unifiedExpanded=false;this.unifiedNames={};this.unifiedNamesOpen=false;this.unifiedManual="";this.unifiedIds=kind==="lock"?[...(this.data.locked_seats||[])]:[];this.error="";}
  @action closeUnified(){if(!this.locked)this.unifiedPicker="";}
  @action unifiedField(k,e){this[k]=e.target.value;if(k==="unifiedEvent"){this.unifiedNames={};this.unifiedRange=0;this.unifiedIds=this.lockPicker?[...(this.unifiedSelectedEvent?.excluded_seats||(!this.unifiedEvent?this.data.locked_seats:[])||[])]:[];}}
  @action chooseUnifiedEvent(value){this.unifiedField("unifiedEvent",{target:{value}});}
  @action chooseReceiveProgram(value){this.changeField("tournament_id",{target:{type:"text",value}});}
  @action unifiedGroup(i){this.unifiedRange=i;}
  @action unifiedToggle(n){if(this.locked)return;const row=this.unifiedBaseRows.find(s=>s.number===n);if(!row||row.blocked&&!row.checked)return;this.unifiedIds=this.unifiedIds.includes(n)?this.unifiedIds.filter(x=>x!==n):[...this.unifiedIds,n].sort((a,b)=>a-b);}
  @action unifiedClear(){this.unifiedIds=[];}
  @action unifiedSelectAll(){this.unifiedIds=this.unifiedBaseRows.filter(s=>!s.blocked).map(s=>s.number);}
  @action unifiedExpand(){this.unifiedExpanded=!this.unifiedExpanded;}
  @action unifiedAdd(){const available=new Set(this.unifiedBaseRows.filter(s=>!s.blocked).map(s=>s.number));const values=[];const bad=[];for(const p of this.unifiedManual.split(/[,;\s]+/).filter(Boolean)){if(/^\d+$/.test(p))values.push(Number(p));else if(/^\d+-\d+$/.test(p)){const [a,b]=p.split("-").map(Number);if(a>=1&&a<=b&&b<=500){for(let n=a;n<=b;n++)values.push(n);}else bad.push(p);}else bad.push(p);}this.error=[...bad,...values.filter(n=>!available.has(n))].length?"Có ô không hợp lệ hoặc không còn trống.":"";this.unifiedIds=[...new Set([...this.unifiedIds,...values.filter(n=>available.has(n))])].sort((a,b)=>a-b);}
  @action async saveUnified(){if(!this.unifiedValid)return;const operation=this.lockPicker?"save_seat_locks":"receive_seats_batch";const payload={seats:this.unifiedIds,tournament_id:this.unifiedEvent||null};if(!this.lockPicker){payload.plan_id=this.unifiedPlan;payload.started_at=this.unifiedDay+"T"+normalizeClock432(this.unifiedClock);payload.guest_names=Object.fromEntries(this.unifiedNameRows.filter(r=>r.name.trim()).map(r=>[r.n,r.name.trim()]));payload.receive_mode=this.unifiedEvent?"competition":"ordinary";}this.pending=makeRequest(operation,payload,this.profile.revision,newKey());await this.sendPending();if(!this.pending&&!this.error){this.unifiedPicker="";if(this.rankEventId)this.loadRank(this.rankEventId);}}
  get selectedPondLocked(){return this.canUnified&&(this.data?.locked_seats||[]).includes(this.selected);}
  get selectedEventExcluded(){return this.canUnified&&this.rankEvent?.excluded_seats?.map(Number).includes(this.selected)&&["open","running"].includes(this.rankEvent.status);}
  @action async unlockSeat(scope){if(!this.canUnified||this.locked||this.form)return;const event=scope==="event"?this.rankEvent:null;if(scope==="event"&&!this.selectedEventExcluded||scope==="pond"&&!this.selectedPondLocked)return;this.pending=makeRequest("save_seat_locks",{seat:this.selected,unlock:true,tournament_id:event?.id||null},this.profile.revision,newKey());await this.sendPending();if(!this.pending&&!this.error&&event)this.loadRank(event.id);}
  @action toggleEventCard(){this.eventCardOpen=!this.eventCardOpen;}
  @action async openEventAdmin(id){if(!this.eventAdminComponent||this.locked)return;if(this.eventAdminId===id&&this.eventAdminModel){this.closeEventAdmin();return;}this.eventAdminModel=null;this.eventAdminId=id;this.tab="live";this.busy=true;try{const item=id?await ajax("/giai-dau/"+id+".json",{data:{manager_pond_id:this.pondId}}):null;if(item&&!item.can_manage)throw new Error("Không có quyền điều hành giải.");this.eventAdminModel={item,manager_context:true,manager_pond:{id:Number(this.pondId),name:this.data.pond.name,address:this.data.pond.address,capacity:this.profile.seat_count},can_create:!id,open_create:!id};requestAnimationFrame(()=>document.querySelector(".sm430-inline-event")?.scrollIntoView({block:"start"}));}catch(e){this.setError(e);this.eventAdminId=null;}finally{this.busy=false;}}
  @action async closeEventAdmin(){this.eventAdminModel=null;this.eventAdminId=null;try{this.update(await ajax(this.path+".json"));}catch(e){this.setError(e);}}
  @action async eventCreated(id){await this.closeEventAdmin();await this.openEventAdmin(id);}
  get rankEvent(){return this.activeEvents.find(t=>String(t.id)===this.rankEventId)||this.activeEvents[0];}
  get multipleRankEvents(){return this.activeEvents.length>1;}
  get rankOptions(){return this.activeEvents.map(t=>({id:String(t.id),title:t.title,selected:String(t.id)===String(this.rankEvent?.id)}));}
  @action rankChoose(e){this.loadRank(e.target.value);}
  @action async loadRank(id,quiet=false){if(!id)return;this.rankEventId=String(id);if(!quiet)this.rankData=null;const pond=this.pondId,seq=++this.rankSeq;try{const r=await ajax("/giai-dau/"+id+".json",{data:{manager_pond_id:pond}});if(seq===this.rankSeq&&this.pondId===pond&&this.rankEventId===String(id)&&!this.isDestroying&&r.can_manage)this.rankData=r;}catch(e){this.setError(e);}}
  get rankModes(){const a=this.rankData?.award_categories||[],k=a.map(x=>x.kind);return [["seat","Chỗ ngồi"],["fish","Đầu cá"],...(!this.rankData||k.includes("most")||this.rankData?.show_most?[["most","Nhiều cá nhất"]]:[]),...(!this.rankData||k.includes("biggest")?[["max","Cá lớn nhất"]]:[]),...(!this.rankData||k.includes("smallest")?[["min","Cá nhỏ nhất"]]:[]),["gift","Quà đã trao"],...(!this.rankData||a.length?[["award","Đang giữ giải"]]:[])].map(([key,label])=>({key,label,icon:({seat:"▦",fish:"🐟",most:"🏅",max:"↑",min:"↓",gift:"🎁",award:"🏆"})[key],active:key===this.rankMode}));}
  @action async changeRankMode(key){this.rankMode=key;this.rankAll=false;if(key!=="seat"&&(!this.rankData||String(this.rankData.id)!==String(this.rankEvent?.id)))await this.loadRank(this.rankEvent?.id);}
  @action toggleRankAll(){this.rankAll=!this.rankAll;}
  get rankResults(){const d=this.rankData;if(!d||String(d.id)!==String(this.rankEvent?.id)||this.rankMode==="seat")return [];const mode=this.rankMode,kg=g=>(g/1000).toLocaleString("vi-VN")+" kg";const rows=mode==="most"?d.count_ranking:mode==="max"||mode==="min"?d.category_rankings?.find(g=>g.kind===(mode==="max"?"biggest":"smallest"))?.rows:null;if(Array.isArray(rows))return rows.map((r,i)=>({key:i,seat:Number(r.seat),rank:r.rank,metric:mode==="most"?(r.score!=null?r.score+" điểm":r.fish_count+" cá"):kg(r.weight_grams),name:r.public_angler,session:r.session_label}));if(mode==="award")return (d.awards||[]).filter(a=>a.result?.seat).map((a,i)=>({key:i,seat:Number(a.result.seat),metric:"🏆 "+a.title,name:a.result.public_angler,session:a.result.session_label}));const metric=mode==="fish"?"count":"delivered_gifts";const repeated=d.repeated_visit_results||[],repeatedSeats=new Set(repeated.map(r=>Number(r.seat)));return [...(d.seats||[]).filter(s=>!repeatedSeats.has(Number(s.number))).map(s=>({seat:Number(s.number),score:s[metric]||0,name:s.public_angler||s.angler_label,session:s.participation_label})),...repeated.map(s=>({seat:Number(s.seat),score:mode==="fish"?s.fish_count:s.delivered_gifts,name:s.public_angler,session:s.session_label}))].filter(s=>s.score>0).sort((a,b)=>b.score-a.score||a.seat-b.seat).map((s,i)=>({...s,key:i,rank:mode==="fish"?i+1:null,metric:s.score+(mode==="fish"?" cá":" quà")}));}
  get rankShown(){return (this.rankAll?this.rankResults:this.rankResults.slice(0,3)).map(r=>({...r,medal:({1:"🥇",2:"🥈",3:"🥉"})[r.rank]|| (r.rank?"#"+r.rank:"")}));}
  get rankVisible(){return this.activeEvents.length&&this.rankMode!=="seat";}
  @tracked seatFilter="all"; @tracked seatGroup="0"; @tracked seatSearch=""; @tracked mobileSeatOpen=false;
  get seatStateTabs(){const rows=this.seats;return [["all","Tất cả","free"],["fishing","Đang câu","occupied"],["ending","Sắp hết","ending"],["late","Quá giờ","late"],["reserved","Đặt trước","reserved"],["free","Ô trống","free"],["locked","Đã khóa","locked"],...(this.activeEvents.some(t=>t.competition)?[["event","Thi đấu","event"]]:[])].map(([key,label,tone])=>({key,label,icon:({all:"▦",fishing:"🎣",ending:"◷",late:"!",reserved:"📅",free:"○",locked:"🔒",event:"🏆"})[key],tone:"sm-"+tone,count:rows.filter(r=>key==="all"||key==="fishing"&&Boolean(r.visit)||key==="event"&&r.competitionLinked||r.state===key).length,active:this.seatFilter===key}));}
  get seatGroups(){return [...Array.from({length:Math.ceil((this.profile?.seat_count||0)/40)},(_,i)=>({key:String(i),label:(i*40+1)+"–"+Math.min((i+1)*40,this.profile.seat_count),active:this.seatGroup===String(i)})),{key:"all",label:"Tất cả",active:this.seatGroup==="all"}];}
  get filteredSeatRows(){const ranks=new Map();for(const r of this.rankResults||[])if(!ranks.has(r.seat))ranks.set(r.seat,{...r,medal:({1:"🥇",2:"🥈",3:"🥉"})[r.rank]||(r.rank?"#"+r.rank:"")});return this.seats.filter(s=>(this.seatFilter==="all"||this.seatFilter==="fishing"&&s.visit||this.seatFilter==="event"&&s.competitionLinked||s.state===this.seatFilter)&&(this.seatGroup==="all"||Math.floor((s.number-1)/40)===Number(this.seatGroup))).map(s=>({...s,time:s.state==="occupied"&&s.visit?localTime(s.visit.ends_at).slice(11,16):s.time,rankRow:ranks.get(s.number),eventExcluded:!!this.rankEvent?.excluded_seats?.map(Number).includes(s.number),eventBadge:!!this.activeEvents.length&&s.eventLinked,pondLocked:s.state==="locked"}));}
  get seatSearchValid(){const n=Number(this.seatSearch);return Number.isInteger(n)&&n>=1&&n<=this.profile?.seat_count;}
  get mobileSeatVisible(){return this.mobileSeatOpen&&!this.form&&!this.embedded&&!this.limitedStaff;}
  @action setSeatFilter(key){this.seatFilter=key;this.seatGroup="all";}
  @action setSeatGroup(key){this.seatGroup=key;}
  @action setSeatSearch(e){this.seatSearch=e.target.value;}
  @action findSeat(e){e?.preventDefault();if(!this.seatSearchValid||this.locked)return;this.seatFilter="all";if(this.seatGroup!=="all")this.seatGroup=String(Math.floor((Number(this.seatSearch)-1)/40));this.selectSeat(Number(this.seatSearch));}
  @action closeMobileSeat(){if(this.locked)return;this.mobileSeatOpen=false;}
  @action seatDrawerKey(e){if(e.key==="Escape"&&this.mobileSeatVisible){e.preventDefault();this.closeMobileSeat();}}

  @tracked giftConsoleEvent=null;
  @tracked giftConsoleVisit=null;
  get giftConsoleComponent(){return this.isOwner&&!this.archived?globalThis[Symbol.for("vn.sorae.component.sorae-gifts-shared")]:null;}
  get visitGiftRows(){return this.visit?.program_gifts||[];}
  get visitGiftPending(){return this.visitGiftRows.reduce((n,g)=>n+g.pending,0);}
  get showGiftCheckout(){return ["checkout","release","release_unpaid"].includes(this.form?.op)&&this.visitGiftPending>0;}
  @action openGiftConsole(eventId,visitId){if(!this.giftConsoleComponent||this.locked||!eventId)return;this.giftConsoleEvent=eventId;this.giftConsoleVisit=visitId||null;}
  @action async closeGiftConsole(){this.giftConsoleEvent=null;this.giftConsoleVisit=null;try{const result=await ajax(this.path+".json");if(!this.isDestroying)this.update(result);}catch(e){this.setError(e);}}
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
  @tracked serviceExpandedGroups=[];
  @tracked cart={};
  @tracked advanced=false;
  @tracked proofExpanded0410=false;
  @tracked timeExpanded0410=false;
  @tracked cartExpanded0410=false;
  get rewardSetup0411(){return !this.embedded&&this.form?.op==="save_reward_rule";}
  get receive0411(){return this.isReceive;}
  get payment0411(){return ["batch_pay","pay"].includes(this.form?.op);}
  get compact0411(){return this.rewardSetup0411||this.receive0411||this.payment0411;}
  get compactProof0411(){return this.compact0410||this.compact0411;}
  get compactStyle0411(){return this.compact0411?"sm0411-compact":"";}
  get receiveClockValid0411(){return /^\d{4}-\d{2}-\d{2}T(?:[01][0-9]|2[0-3]):[0-5][0-9]$/.test(this.startValue)&&/^\d{4}-\d{2}-\d{2}T(?:[01][0-9]|2[0-3]):[0-5][0-9]$/.test(this.endValue)&&Date.parse(this.endValue+"+07:00")>Date.parse(this.startValue+"+07:00");}
  get receiveEndDay0411(){return shortDay(this.endValue.slice(0,10));}
  shortEndLabel(value,start){return value.slice(11,16)+(value.slice(0,10)===start?"":" · "+shortDay(value.slice(0,10)));}
  get receiveEndLabel(){return this.shortEndLabel(this.endValue,this.draft.start_day);}
  get startShortDay(){return shortDay(this.draft.start_day);}
  get endShortDay(){return shortDay(this.draft.end_day);}
  @action changeShortDay(key,e){const raw=normalizeShortDay(e.target.value);const ref=this.shortDateAnchors?.[key]||localTime(this.now).slice(0,10);const full=resolveShortDay(raw,ref);this.changeField(key,{target:{type:"text",value:full||raw}});}

  get receiveEndClock0411(){return this.endValue.slice(11,16);}
  get receiveDuration0411(){return this.receiveClockValid0411?duration((Date.parse(this.endValue+"+07:00")-Date.parse(this.startValue+"+07:00"))/60000):"—";}
  get oldDebtInput0411(){return moneyInput0411(this.draft.old_debt_amount);}
  get paymentMethods0411(){return payments.map(p=>({...p,selected:this.draft.payment_method===p.value}));}
  @action selectMethod0411(value){this.changeField("payment_method",{target:{type:"text",value}});}
  get singlePay0411(){return this.groupPayForm&&this.payRows.length===1;}
  get directPay0411(){return this.payment0411&&!this.groupPayForm;}
  get directPayVisit0411(){return this.form?.paymentVisit||this.visit;}
  get directPayRemaining0411(){return money(Math.max(0,Number(this.directPayVisit0411?.balance||0)-Number(this.draft.amount||0)));}
  get directPayDue0411(){return money(this.directPayVisit0411?.balance||0);}
  get directPayInvalid0411(){const a=String(this.draft.amount??"");return !/^\d{1,15}$/.test(a)||Number(a)<1||Number(a)>Number(this.directPayVisit0411?.balance||0);}
  get scheduleDays0411(){const selected=String(this.draft.weekdays||"").split(",");return ["CN","T2","T3","T4","T5","T6","T7"].map((label,i)=>({label,value:String(i),selected:selected.includes(String(i))}));}
  @action toggleScheduleDay0411(value){if(this.locked)return;const days=new Set(String(this.draft.weekdays||"").split(",").filter(Boolean));if(days.has(value))days.delete(value);else days.add(value);this.draft={...this.draft,weekdays:[...days].sort().join(",")};}
  get rewardDefaultName0411(){const d=this.draft;if(d.kind==="flip"){const fish=this.inventoryTypes.find(f=>String(f.id)===String(d.fish_type_id));return ("Lật vợt "+(fish?.name||"")+" · "+money(d.amount)+(d.price_unit==="kg"?"/kg":"/con")).slice(0,120);}return ("Khuyên "+(Number(d.amount)>0?money(d.amount):d.gift_name||"thưởng")).slice(0,120);}
  get rewardStock0411(){return this.rewardRules.find(r=>String(r.id)===String(this.draft.id)&&r.track_stock);}
  get compact0410(){return (this.servicePicker||this.rewardForm||this.quickReward||this.timedCatch||this.isClockEdit);}
  get compactStyle0410(){return this.compact0410?"sm0410-compact "+(this.servicePicker?"sm0410-service":this.isClockEdit?"sm0410-clock":this.quickReward?"sm0410-reward":this.rewardForm?"sm0410-gift":"sm0410-catch"):"";}
  @action toggleProof0410(){this.proofExpanded0410=!this.proofExpanded0410;}
  @action toggleTime0410(){this.timeExpanded0410=!this.timeExpanded0410;}
  @action toggleCart0410(){this.cartExpanded0410=!this.cartExpanded0410;}
  get validCatchTime0410(){return /^\d{4}-\d{2}-\d{2}T(?:[01][0-9]|2[0-3]):[0-5][0-9]$/.test(this.draft.occurred_at||"")&&Number.isFinite(Date.parse(this.draft.occurred_at+"+07:00"));}
  get catchTimeLabel0410(){return this.validCatchTime0410?this.catchDay.split("-").reverse().join("/")+" · "+this.catchHour:"Giờ lên cá chưa hợp lệ";}
  get startClock0410(){return this.draft.start_clock0410??this.draft.start_hour+":"+this.draft.start_minute;}
  get endClock0410(){return this.draft.end_clock0410??this.draft.end_hour+":"+this.draft.end_minute;}
  get validEditClock0410(){return /^\d{4}-\d{2}-\d{2}$/.test(this.draft.start_day)&&/^\d{4}-\d{2}-\d{2}$/.test(this.draft.end_day)&&normalizeClock432(this.startClock0410)&&normalizeClock432(this.endClock0410)&&Date.parse(this.endValue+"+07:00")>Date.parse(this.startValue+"+07:00");}
  get ringQuick0410(){return this.quickReward&&this.draft.kind==="ring";}
  get quickGift0410(){return this.quickRewardRule?.gift_name||"";}
  get quickSample0410(){const id=this.quickRewardRule?.sample_image_id||this.selectedClaimRule?.sample_image_id;return id?this.path+"/images/"+id:null;}
  get catchLinkLabel0410(){return this.rewardCatchChoices.find(x=>x.value===String(this.draft.catch_id||""))?.label||"Cá mới lên";}
  @action stepField0410(name,delta){const next=Math.max(1,Math.min(1000,(Number(this.draft[name])||1)+delta));this.changeField(name,{target:{type:"number",value:String(next)}});}

  @tracked manualEnd=false;
  @tracked billOpen=true;
  @tracked catchItem=null;
  @tracked historyOpen=false;
  @tracked visitHistory=null;
  @tracked visitHistoryLoading=false;
  @tracked visitHistoryError="";
  @tracked visitHistoryFilter="all";
  visitHistorySeq=0;
  @tracked serviceQuery="";
  @tracked liveHistory=[];
  refreshing=false;
  reportAfterReceive=false;
  get embedded(){return Boolean(this.args.embedded);}
  get liveWeighComponent(){return globalThis[Symbol.for("vn.sorae.component.sorae-live-weigh-shared")];}
  get compactCustomer(){return ["receive","edit_guest"].includes(this.form?.op)&&!(this.form.op==="receive"&&this.booking);}
  get guestSuggestions(){
    if(!this.compactCustomer||this.draft.customer_id)return [];
    const n=this.draft.guest_name||"",p=this.draft.guest_phone||"";
    if(!n.trim()&&!p.trim())return [];
    return (this.data?.customers||[]).filter(c=>c.active&&((n.trim()&&matches(n,c.name))||(p.trim()&&matches(p,c.phone)))).sort((a,b)=>(b.last_visit||"").localeCompare(a.last_visit||"")).slice(0,5);
  }
  get servicePicker(){return this.form?.op==="add_services";}
  get serviceGroups(){return [{...choice("frequent","★ Chọn nhanh"),tone:"teal"},{...choice("","Tất cả"),tone:"blue"},...(this.data?.categories||[]).map(c=>({...choice(c.id,groupIcon(c)+" "+c.name+(c.active?"":" · Ngừng bán")),tone:groupTone(c),inactive:!c.active}))].map(c=>({...c,selected:c.value===this.serviceGroup,css:"sm-btn-"+c.tone}));}
  get serviceProducts(){
    const query=this.serviceQuery.trim(),usage=this.extension.service_usage||{};
    let products=activeCatalog(this.data).filter(p=>(query||!this.serviceGroup||this.serviceGroup==="frequent"||String(p.category_id)===this.serviceGroup)&&matches(query,p.name,p.unit));
    if(!query&&this.serviceGroup==="frequent")products=[...products].sort((a,b)=>(Number(usage[b.id])||0)-(Number(usage[a.id])||0)||a.name.localeCompare(b.name,"vi")).slice(0,10);
    return products.map(p=>({...p,quantity:this.cart[p.id]||0,priceLabel:money(p.price),none:!this.cart[p.id],total:money(p.price*(this.cart[p.id]||0)),icon:productIcon(p,this.data.categories.find(c=>c.id===p.category_id)),tone:"sm-tone-"+groupTone(this.data.categories.find(c=>c.id===p.category_id))}));
  }
  get serviceSections(){
    const products=this.serviceProducts;if(!products.length)return [];
    if(this.serviceQuery.trim()||this.serviceGroup)return [{id:"results",label:"",open:true,collapsible:false,rows:products}];
    return (this.data.categories||[]).map(c=>{const id=String(c.id),rows=products.filter(p=>String(p.category_id)===id);return {id,label:groupIcon(c)+" "+c.name,count:rows.length,open:this.serviceExpandedGroups.includes(id),collapsible:true,rows};}).filter(g=>g.count);
  }
  @action toggleServiceSection(id){this.serviceExpandedGroups=this.serviceExpandedGroups.includes(id)?this.serviceExpandedGroups.filter(x=>x!==id):[...this.serviceExpandedGroups,id];}
  get cartViews(){return this.cartItems.map(r=>{const p=this.data.products.find(p=>String(p.id)===r.product_id);return {...r,name:p?.name,total:money(r.quantity*(p?.price||0)),active:!!p?.active};});}
  @action searchServices(e){this.serviceQuery=e.target.value;}
  @action addProductToGroup(c){this.openForm("save_product",{category_id:c.id});}
  get cartItems(){return Object.entries(this.cart).filter(([,q])=>q>0).map(([product_id,quantity])=>({product_id,quantity}));}
  get cartTotal(){return money(this.cartItems.reduce((sum,r)=>sum+r.quantity*(this.data.products.find(p=>String(p.id)===r.product_id)?.price||0),0));}
  get cartEmpty(){return !this.cartItems.length;}
  get isReceive(){return this.form?.op==="receive";}
  get isClockEdit(){return this.form?.op==="edit_session";}
  get showClock(){return this.isReceive||this.isClockEdit;}
  get startValue(){return this.draft.start_day+"T"+((this.isClockEdit&&this.compact0410||this.receive0411)?normalizeClock432(this.startClock0410):this.draft.start_hour+":"+this.draft.start_minute);}
  get endValue(){
    if(this.manualEnd||this.isClockEdit)return this.draft.end_day+"T"+((this.isClockEdit&&this.compact0410||this.receive0411)?normalizeClock432(this.endClock0410):this.draft.end_hour+":"+this.draft.end_minute);
    const plan=this.activePlans.find(p=>String(p.id)===String(this.draft.plan_id));
    const ms=Date.parse(this.startValue+"+07:00");
    return Number.isFinite(ms)&&plan?localTime(ms+plan.minutes*60000):"";
  }
  get endLabel(){return this.endValue.replace("T"," · ");}
  get visitStart(){return clock(this.visit?.started_at);}
  get visitEnd(){return clock(this.visit?.ends_at);}
  get visitPhone(){return this.visit?.guest_phone||"";}
  get fishingLines(){return this.visibleLines.filter(l=>l.kind!=="service"&&l.kind!=="fish_sale").map(l=>l.kind==="event_fee"?{...l,name:"Khoản thu đã ghi trước nâng cấp"}:l);}
  get serviceLines(){return this.visibleLines.filter(l=>l.kind==="service");}
  get canMoveVisit(){const event=this.data?.live_events?.find(t=>String(t.id)===String(this.visit?.tournament_id));return !this.visit?.tournament_active||event?.competition===false;}
  get currentProgramVisit(){return !this.embedded||!this.visit?.tournament_id||String(this.visit.tournament_id)===String(this.programId);}
  get embeddedEvent(){
    if(!this.embedded||!this.programId)return null;
    const id=String(this.programId), info=this.args.programInfo;
    return (this.data?.live_events||[]).find(t=>String(t.id)===id)||(info&&String(info.id)===id?info:null);
  }
  eventOpen(t){
    return !!t&&((t.mode==="live"&&["open","running"].includes(t.status))||(t.mode==="registered"&&["closed","running"].includes(t.status)))&&Date.parse(t.ends_at_iso||t.ends_at)>this.now;
  }
  eventBlockReason(seat=this.selected, booking=this.booking){
    if(!this.embedded)return "";
    if(!this.profile)return "Đang tải thông tin hồ.";
    if(this.archived)return "Hồ đã lưu trữ, không thể nhận ô.";
    if(this.data?.integration_available===false)return "Chưa kết nối được SORAE TRỰC TIẾP.";
    const t=this.embeddedEvent,n=Number(seat);
    if(!t)return "Không tìm thấy giải đang điều hành. Tải lại trang giải.";
    if(!Number.isInteger(n)||n<1||n>Number(this.profile.seat_count)||n>Number(t.capacity))return "Ô này không có trong cả sơ đồ hồ và giải đấu. Kiểm tra số ô.";
    if((t.excluded_seats||[]).map(Number).includes(n))return "Ô này không tham gia giải. Nhận ô độc lập ở sơ đồ hồ nếu cần.";
    if(!this.eventOpen(t))return "Giải đã hết giờ hoặc chưa mở nhận ô. Kiểm tra trạng thái và giờ kết thúc giải.";
    if(booking?.tournament_id&&String(booking.tournament_id)!==String(t.id))return "Ô đặt trước thuộc giải khác. Nhận khách trong đúng chương trình.";
    return "";
  }
  get receiveBlockReason(){return (this.data?.locked_seats||[]).includes(this.selected)?"Ô đang khóa. Mở khóa trước khi nhận.":this.eventBlockReason();}
  get receiveHere(){return !this.receiveBlockReason;}
  get competitionSummary(){
    if(!this.visit?.tournament_active||!this.currentProgramVisit)return null;
    if(this.embedded&&this.args.competitionInfo)return this.args.competitionInfo;
    const species=new Map();
    for(const c of this.visit.live_catches||[]){
      const name=c.species||"Chưa ghi loại cá", row=species.get(name)||{count:0,grams:0,weighed:0};
      row.count+=c.quantity||1;if(c.grams!=null){row.grams+=c.grams;row.weighed++;}species.set(name,row);
    }
    return {countLabel:(this.visit.live_fish_count||0)+" con",fishSummary:[...species].map(([name,r])=>({species:name,label:[r.count+" con",r.weighed?(r.grams/1000).toLocaleString("vi-VN")+" kg":"",r.count>r.weighed?(r.count-r.weighed)+" chưa cân":""].filter(Boolean).join(" · ")})),awardLabels:[]};
  }
  get currentProgramLinked(){return this.visit?.tournament_active;}
  @action async backgroundRefresh(){
    if(document.hidden||this.isDestroying||this.busy||this.pending||this.form||this.unifiedPicker||this.catchItem||this.refreshing||!this.pondId||this.tab!=="seats")return;
    const pond=this.pondId;this.refreshing=true;
    try{const r=await ajax(this.path+".json");if(!this.isDestroying&&this.pondId===pond&&!this.busy&&!this.pending&&!this.form&&this.tab==="seats"&&(!this.profile||!r.profile||Number(r.profile.revision)>=Number(this.profile.revision))){this.update(r);if(this.rankEvent?.id&&this.isOwner)void this.loadRank(this.rankEvent.id,true);}}
    catch(e){this.syncFailed=true;if([403,404].includes(e?.jqXHR?.status??e?.status)){this.data=null;this.setError(e);}}
    finally{this.refreshing=false;}
  }
  get canQuickCustomer(){return this.isReceive&&!this.draft.customer_id&&!this.limitedStaff&&this.moduleOn("customers")&&(this.isOwner||(this.extension.permissions||[]).includes("save_customer"));}
  @action chooseGuest(c){if(!this.locked)this.draft={...this.draft,save_as_customer:false,customer_id:String(c.id),old_debt_amount:0,guest_name:c.name,guest_phone:c.phone||""};}
  @action clearGuest(){this.draft={...this.draft,save_as_customer:false,customer_id:"",old_debt_amount:0,guest_name:"",guest_phone:""};}
  @action setGroup(group){this.serviceGroup=group;}
  @action adjustProduct(id,delta){if(!this.locked)this.cart={...this.cart,[id]:Math.min(1000,Math.max(0,(this.cart[id]||0)+delta))};}
  @action toggleAdvanced(){this.advanced=!this.advanced;}
  @action toggleEnd(){if(!this.manualEnd){const v=this.endValue;if(v)this.draft={...this.draft,end_day:v.slice(0,10),end_hour:v.slice(11,13),end_minute:v.slice(14,16),end_clock0410:v.slice(11,16)};}this.manualEnd=!this.manualEnd;if(this.manualEnd)this.shortDateAnchors={...this.shortDateAnchors,end_day:this.draft.end_day};}
  @action toggleBill(){this.billOpen=!this.billOpen;}
  @action async toggleHistory(){
    if(this.historyOpen){this.closeVisitHistory();return;}
    if(this.form)return;
    this.historySeat=this.selected;this.historyScope=this.visit?"current":"all";this.historyVisitId=this.visit?.id||null;this.seatHistory=null;this.historyOpen=true;this.visitHistoryFilter="all";
    if(this.historyVisitId)await this.fetchVisitHistory(1);else await this.fetchSeatHistory(1);
    requestAnimationFrame(()=>document.querySelector(".sm-history-dialog .sm-history-close")?.focus());
  }
  @action closeVisitHistory(){this.historyOpen=false;this.visitHistory=null;this.visitHistoryError="";this.visitHistoryLoading=false;this.visitHistorySeq++;}
  async fetchVisitHistory(page){
    this.compactExpanded={...this.compactExpanded,visitHistoryRows:false};
    const id=this.historyVisitId||this.visit?.id,pond=this.pondId,seq=++this.visitHistorySeq;
    if(!id)return;
    this.visitHistoryLoading=true;this.visitHistoryError="";this.visitHistory=null;
    try{const r=await ajax(this.path+"/visits/"+encodeURIComponent(id)+"/history.json",{data:{page,filter:this.visitHistoryFilter}});
      if(!this.isDestroying&&seq===this.visitHistorySeq&&this.historyOpen&&pond===this.pondId&&String(id)===String(this.historyVisitId||this.visit?.id))this.visitHistory=r;
    }catch(e){if(seq===this.visitHistorySeq)this.visitHistoryError=e?.jqXHR?.responseJSON?.errors?.join(" · ")||e?.message||"Không tải được lịch sử.";}
    finally{if(seq===this.visitHistorySeq)this.visitHistoryLoading=false;}
  }
  async fetchSeatHistory(page){
    this.compactExpanded={...this.compactExpanded,historySeatRows:false};
    const pond=this.pondId,seat=this.historySeat,seq=++this.visitHistorySeq;this.visitHistoryLoading=true;this.visitHistoryError="";
    try{const x=await ajax(this.path+"/seats/"+seat+"/history.json",{data:{page,from:this.seatHistoryFrom,to:this.seatHistoryTo}});if(seq===this.visitHistorySeq&&pond===this.pondId&&this.historyOpen)this.seatHistory=x;}
    catch(e){if(seq===this.visitHistorySeq)this.visitHistoryError=e?.message||"Không tải được lịch sử ô.";}finally{if(seq===this.visitHistorySeq)this.visitHistoryLoading=false;}
  }
  @action historyMode(mode){this.historyScope=mode;this.visitHistory=null;this.historyVisitId=mode==="current"?this.visit?.id:null;if(mode==="all")this.fetchSeatHistory(1);else this.fetchVisitHistory(1);}
  @action seatHistoryDate(key,e){this[key]=e.target.value;}
  @action seatHistoryFilter(){this.historyVisitId=null;this.visitHistory=null;this.fetchSeatHistory(1);}
  @action historyChoose(id){this.historyVisitId=id;this.fetchVisitHistory(1);}
  @action historySeatPage(delta){this.fetchSeatHistory(Math.max(1,(this.seatHistory?.page||1)+delta));}
  get historySeatNext(){return this.seatHistory&&this.seatHistory.page*20<this.seatHistory.total;}
  get historySeatPrev(){return this.seatHistory?.page>1;}
  get historyIsAll(){return this.historyScope==="all";}
  get historySeatRows(){return (this.seatHistory?.visits||[]).map(v=>({...v,startLabel:stamp(v.started_at),endLabel:stamp(v.ends_at),closedLabel:v.closed_at?"Trả "+stamp(v.closed_at):"Chưa trả ô",time:stamp(v.started_at)+" – "+stamp(v.ends_at),totalLabel:money(v.subtotal),dueLabel:money(v.balance),statusLabel:({open:"Đang câu",released:"Đã trả ô",paid:"Đã tất toán",cancelled:"Đã hủy"})[v.status]}));}
  @action filterVisitHistory(filter){this.visitHistoryFilter=filter;this.fetchVisitHistory(1);}
  @action retryVisitHistory(){if(this.historyVisitId)this.fetchVisitHistory(1);else this.fetchSeatHistory(1);}
  @action pageVisitHistory(delta){if(this.visitHistory)this.fetchVisitHistory(this.visitHistory.page+delta);}
  @action historyKeyDown(e){if(e.key==="Escape"){e.preventDefault();this.closeVisitHistory();return;}if(e.key!=="Tab")return;const nodes=[...e.currentTarget.querySelectorAll("button:not(:disabled)")];if(!nodes.length)return;if(e.shiftKey&&document.activeElement===nodes[0]){e.preventDefault();nodes.at(-1).focus();}else if(!e.shiftKey&&document.activeElement===nodes.at(-1)){e.preventDefault();nodes[0].focus();}}
  get visitHistoryFilters(){return [["all","☷ Tất cả","gray"],["visit","◷ Lượt câu","blue"],["fish","🐟 Báo / cân cá","teal"],["service","🛒 Dịch vụ","amber"],["payment","▣ Thanh toán","green"],["reward","🎁 Rung / Quà","purple"]].map(([id,label,tone])=>({id,label,tone,selected:id===this.visitHistoryFilter}));}
  get visitHistoryRows(){return (this.visitHistory?.entries||[]).map(r=>({...r,time:stamp(r.at),actorLabel:r.actor?"@"+r.actor:r.actor_id?"ID "+r.actor_id:"Không lưu người thực hiện",icon:({visit:"◷",fish:"🐟",service:"🛒",payment:"▣",reward:"🎁"})[r.category],images:(r.image_ids||[]).map(id=>({id,url:this.path+"/images/"+id})),amountLabel:r.amount==null?"":money(r.amount),methodLabel:methodLabel(r.method),tone:"sm-tone-"+({visit:"blue",fish:"teal",service:"amber",payment:"green",reward:"purple"}[r.category]||"blue")}));}
  get visitHistoryPrev(){return (this.visitHistory?.page||1)>1;}
  get visitHistoryNext(){return this.visitHistory&&this.visitHistory.page*50<this.visitHistory.total;}
  get historyTimeMetrics(){const v=this.visitHistory?.visit;if(!v)return [];return [...(v.session_ca?[{label:"Ca",value:v.session_ca}]:[]),{label:"Nhận ô",value:stamp(v.started_at)},{label:"Hết ca",value:stamp(v.ends_at)},{label:"Trả ô",value:v.closed_at?stamp(v.closed_at):"Chưa trả"},{label:"Tổng hóa đơn",value:money(v.subtotal)},{label:"Đã thu",value:money(v.paid_amount)},{label:"Còn thu",value:money(v.balance)}];}
  get visitRewardMetrics(){return this.rewardMetrics(this.visitHistory?.rewards);}
  get canSettleReward(){return !this.archived&&(this.isOwner||this.extension.permissions?.includes("settle_reward"));}
  get visitRewardRows(){return (this.visit?.visit_reward_rows||[]).map(r=>({...r,images:imageLinks(r,this.path),time:stamp(r.at),amountLabel:money(r.amount),creditLabel:money(r.credit),paidLabel:money(r.paid),balanceLabel:money(r.balance),giftPending:r.gift_pending,canSettle:this.canSettleReward&&!!r.claim_id&&(r.balance>0||r.gift_pending)}));}
  get visitRewardDue(){return this.visit?.visit_reward_summary?.pending||0;}
  get visitRewardDueLabel(){return money(this.visitRewardDue);}
  @action payVisitReward(r){this.openForm("settle_reward",{...r,id:r.claim_id||r.id,giftPending:r.giftPending});}
  get activeRewardMetrics(){const r=this.visit?.visit_reward_summary;return r&&(r.total>0||r.gift_count>0||r.pending>0)?this.rewardMetrics(r):[];}
  rewardMetrics(r){return r?[{label:"Tiền thưởng",value:money(r.total)},{label:"Đã cấn trừ",value:money(r.offset)},{label:"Trả bằng tiền",value:money(r.cash)},{label:"Quà hiện vật",value:r.gift_count},...(r.pending>0?[{label:"Hồ phải trả khách",value:money(r.pending)}]:[])]:[];}
  @action historyVoidCatch(r){this.closeVisitHistory();this.openForm("void_catch",r);}
  @tracked finalWeight=false;
  @action openFinalWeight(){return this.openCatch(true);}
  @action async openCatch(finalWeight=false){
    if(this.locked)return;
    this.finalWeight=finalWeight===true;
    if(this.embedded){if(!this.currentProgramVisit||!this.visit?.tournament_active){this.error="Liên kết lượt câu với giải trước khi báo cá.";return;}this.args.onWeigh?.(this.selected);return;}
    if(!this.visit?.tournament_active){this.openForm(!this.isOwner&&!this.extension.permissions?.includes("record_catch")?"managed_catch":"record_catch");return;}
    this.busy=true;
    try{const r=await ajax("/giai-dau/"+this.visit.tournament_id+".json",{data:{manager_pond_id:this.pondId,seat:this.selected}});
      if(!r.can_manage||!["running","settling"].includes(r.status)||!this.liveWeighComponent)throw new Error("Giải không còn nhận báo cá hoặc chưa cập nhật plugin.");
      this.catchItem=r;
    }catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action async closeCatch(){this.catchItem=null;await this.backgroundRefresh();if(this.rankEventId)await this.loadRank(this.rankEventId);}


  @action async retryEmbedded(){if(this.busy)return;this.busy=true;this.error="";try{if(!/^\d+$/.test(this.pondId))throw new Error("Chưa xác định được hồ liên kết của giải.");const r=await ajax(this.path+".json");if(!this.isDestroying)this.update(r);}catch(e){if(!this.isDestroying)this.setError(e);}finally{if(!this.isDestroying)this.busy=false;}}
  constructor() {
    super(...arguments);
    this.ponds=this.args.model?.ponds||[];this.pondAdmin=this.args.model?.is_admin===true;
    if(this.embedded){
      this.pondId=String(this.args.pondId);this.programId=String(this.args.programId);this.selected=Number(this.args.seat);
      this.retryEmbedded();
      this.timer=setInterval(()=>{this.now=Date.now()+this.clockOffset;},15000);
      this.syncTimer=setInterval(()=>this.backgroundRefresh(),10000);
      return;
    }
    const params=new URLSearchParams(window.location?.search||"");
    this.defaultPond=String(this.args.model?.default_pond_id||"");
    const valid=id=>this.ponds.some(p=>String(p.id)===String(id)&&!p.archived_at&&!p.hidden_from_picker);
    const explicit=params.get("pond_id");
    const recent=this.recentPond();
    const active=this.ponds.filter(p=>!p.archived_at&&!p.hidden_from_picker);
    const preselected=explicit&&this.ponds.some(p=>String(p.id)===explicit)?explicit:valid(this.defaultPond)?this.defaultPond:valid(recent)?recent:active.length===1?String(active[0].id):null;
    if(this.ponds.some(p=>String(p.id)===preselected)){
      this.pondId=preselected;
      this.selected=Math.max(1,Number(params.get("seat"))||1);this.mobileSeatOpen=params.has("seat");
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
  get archiveExpiry(){return this.data?.pond?.purge_at?stamp(this.data.pond.purge_at):"";}
  get archived(){return Boolean(this.profile?.archived_at);}
  get allSeatChoices(){const count=this.embedded?Math.min(this.profile?.seat_count||0,Number(this.embeddedEvent?.capacity)||0):this.profile?.seat_count||0;return Array.from({length:count},(_,i)=>i+1).filter(n=>!(this.data?.locked_seats||[]).includes(n)).map(n=>choice(n,"Ô "+n));}
  get calendarRows(){return (this.data?.calendar_bookings||[]).filter(b=>!this.bookingDay||localTime(b.arrival_at).slice(0,10)===this.bookingDay).map(b=>({...b,when:stamp(b.arrival_at)+" – "+stamp(b.ends_at),depositLabel:money(b.deposit_amount),occupied:this.data.visits.some(v=>v.seat===b.seat)}));}
  @action filterBooking(e){this.bookingDay=e.target.value;}
  @action calendarAction(op,b){if(this.locked)return;this.openForm(op,b);}
  get bulkForm(){return this.form?.op==="batch_release";}
  get bulkCandidates(){return (this.data?.visits||[]).filter(v=>{
    if(v.tournament_active&&!this.isOwner)return false;
    const events=this.data?.protected_seat_events?.[v.seat];
    if(events?.length)return v.tournament_active&&events.every(id=>String(id)===String(v.tournament_id));
    return v.tournament_active||!(this.data?.protected_seats||[]).includes(v.seat);
  }).map(v=>({...v,giftPending:(v.program_gifts||[]).reduce((n,g)=>n+g.pending,0),checked:this.bulkIds.includes(v.id),expired:Date.parse(v.ends_at)<=this.now,balanceLabel:money(v.balance),time:stamp(v.ends_at)}));}
  get bulkSeatRows(){const candidates=new Map(this.bulkCandidates.map(v=>[v.seat,v]));return this.seats.map(s=>{const v=candidates.get(s.number);return {...s,visitId:v?.id,checked:!!v?.checked,blocked:!v,css:"sm-seat sm-"+s.state+(v?.checked?" sm-bulk-selected":"")};});}
  get bulkSelected(){return this.bulkCandidates.filter(v=>v.checked);}
  get bulkGiftPending(){return this.bulkSelected.reduce((n,v)=>n+v.giftPending,0);}
  get bulkDebt(){return money(this.bulkSelected.reduce((sum,v)=>sum+v.balance,0));}
  get bulkUnpaidCount(){return this.bulkSelected.filter(v=>v.balance>0).length;}
  get bulkPaidCount(){return this.bulkSelected.length-this.bulkUnpaidCount;}
  get bulkBlocked(){return this.locked||!this.bulkSelected.length||this.bulkSelected.length!==this.bulkIds.length||!this.draft.confirm_release||(this.bulkUnpaidCount>0&&!this.draft.confirm_unpaid);}
  @action bulkToggle(id){if(this.locked||!this.bulkCandidates.some(v=>v.id===id))return;this.bulkIds=this.bulkIds.includes(id)?this.bulkIds.filter(x=>x!==id):[...this.bulkIds,id];this.draft={...this.draft,confirm_release:false,confirm_unpaid:false};}
  @action bulkCheck(id,e){if(e.target.checked!==this.bulkIds.includes(id))this.bulkToggle(id);}
  @action bulkSelect(mode){if(this.locked)return;this.bulkIds=this.bulkCandidates.filter(v=>mode==="clear"?false:mode==="all"?true:mode==="expired"?v.expired:v.expired&&!v.balance).map(v=>v.id);this.draft={...this.draft,confirm_release:false,confirm_unpaid:false};}
  get billFilters(){return [["all","▦ Tất cả","neutral"],["active","🎣 Đang câu","green"],["due","◷ Chưa thu","amber"],["debt","⚠ Công nợ","red"],["paid","✓ Đã thu đủ","blue"]].map(([key,label,tone])=>({key,tone,label:this.billBoard?.counts?label+" ("+(this.billBoard.counts[key]||0)+")":label,selected:this.billFilter===key}));}
  get billSummary(){const b=this.billBoard;if(!b)return [];const label=v=>v===null?"Chưa xác định":money(v);return [{label:"Chưa thu đang câu",value:label(billingAmount(b.active_due)),tone:"sm-tone-amber"},{label:"Nợ lượt đã trả ô",value:label(billingAmount(b.debt)),tone:"sm-tone-red"},{label:"Tổng còn phải thu",value:label(billingTotal(b.active_due,b.debt)),tone:"sm-tone-blue"}];}
  get manualDebtLabel(){return this.billBoard?.manual_debt?money(this.billBoard.manual_debt):null;}
  get billRows(){const today=this.billBoard?.today||localDate(new Date(this.now)),yesterday=this.billBoard?.yesterday||localDate(new Date(this.now-86400000));return (this.billBoard?.rows||[]).map(v=>{const balance=billingAmount(v.balance),day=localTime(v.closed_at||v.started_at).slice(0,10);return {...v,balance,dayGroup0410:day===today?"today":v.status==="open"&&day!==today?"older_open":day===yesterday?"yesterday":"older",checked:this.billIds.includes(v.id),canPay:balance!==null&&balance>0,actionLabel:v.status==="released"?"Thu nợ":"Thu tiền",stateLabel:v.status==="open"?(Date.parse(v.ends_at)<this.now?"⏰ Hết ca":Date.parse(v.ends_at)-this.now<=(this.profile?.warning_minutes||30)*60000?"◷ Sắp hết ca":"🎣 Đang câu"):"↪ Đã trả ô",visitTone:v.status==="open"?(Date.parse(v.ends_at)<this.now?"overdue":Date.parse(v.ends_at)-this.now<=(this.profile?.warning_minutes||30)*60000?"due":"running"):"closed",paymentLabel:balance===null?"Chưa xác định":balance===0?"✓ Đã thu đủ":v.status==="released"?"⚠ Công nợ":v.paid_amount>0?"◷ Thu một phần":"◷ Chưa thu",paymentTone:balance===null?"due":balance===0?"paid":v.status==="released"?"debt":"due",closedTime:v.closed_at?stamp(v.closed_at):null,durationText:v.closed_at?Math.max(0,Math.round((Date.parse(v.closed_at)-Date.parse(v.started_at))/60000))+" phút":null,expectedEnd:v.status==="open"&&v.ends_at?stamp(v.ends_at):null,tone:balance===0?"sm-tone-green":v.status==="released"?"sm-tone-red":v.paid_amount>0?"sm-tone-blue":"sm-tone-amber",totalLabel:billingMoney(v.subtotal),paidLabel:billingMoney(v.paid_amount),creditLabel:billingMoney([v.award_credit,v.deposit_credit,v.fish_credit,v.debt_waiver,v.discount].reduce(billingTotal,0)),balanceLabel:billingMoney(balance),time:stamp(v.started_at),detailOpen:this.billDetailId!==null&&String(this.billDetailId)===String(v.id)};});}
  get billChosen(){return this.billVisible0410.filter(v=>v.canPay&&v.checked);}
  get billChosenTotal(){return billingMoney(this.billChosen.reduce((n,v)=>billingTotal(n,v.balance),0));}
  get billPayBlocked(){return this.locked||this.archived||this.billLoading||!this.billBoard||Number(this.billBoard.revision)!==Number(this.profile?.revision);}
  get billPrev(){return (this.billBoard?.page||1)>1;}
  get billNext(){return this.billBoard&&this.billBoard.page*50<this.billBoard.total;}
  clearBillDetail(){this.billDetailSeq++;this.billDetail=null;this.billDetailId=null;this.billDetailLoading=false;this.billDetailError="";}
  clearBillBoard(){this.billSeq++;this.clearBillDetail();this.billPond="";this.billBoard=null;this.billIds=[];this.billYesterday0410=false;this.billFilter="active";this.billQuery="";this.billAppliedQuery="";this.billError="";this.billLoading=false;}
  async syncBillBoard(){if(this.embedded||this.limitedStaff||!this.profile||!this.showSeats)return;if(this.billPond!==this.pondId){this.clearBillBoard();this.billPond=this.pondId;}if((!this.billLoading||this.billRequestedRevision!==this.profile.revision)&&(!this.billBoard||Number(this.billBoard.revision)!==Number(this.profile.revision)||this.billBoard.today&&this.billBoard.today!==localDate(new Date(this.now))))await this.fetchBillBoard(this.billBoard?.page||1);}
  async fetchBillBoard(page=1){
    if(this.embedded||this.limitedStaff||!this.profile||!this.showSeats)return;
    const seq=++this.billSeq,pond=this.pondId;
    this.billLoading=true;this.billRequestedRevision=this.profile.revision;this.billError="";
    try{const b=await ajax(this.path+"/billing.json",{data:{page,filter:this.billFilter,q:this.billAppliedQuery,period:this.billPeriod0410}});
      if(!this.isDestroying&&seq===this.billSeq&&this.pondId===pond&&this.showSeats){
        const wasOpen=this.billDetailId;const changed=this.billBoard?.revision!==b.revision;this.billBoard=b;this.billIds=this.billIds.filter(id=>b.rows.some(v=>v.id===id&&v.balance>0));
        if(wasOpen!==null){if(!b.rows.some(v=>String(v.id)===String(wasOpen)))this.clearBillDetail();else if(changed)this.fetchBillDetail(wasOpen,1);}
      }
    }catch(e){if(seq===this.billSeq){if([403,404].includes(e?.jqXHR?.status??e?.status)){this.billBoard=null;this.clearBillDetail();this.billIds=[];}this.billError=e?.jqXHR?.responseJSON?.errors?.join(" · ")||e?.message||"Không tải được hóa đơn. Thử lại.";}}
    finally{if(seq===this.billSeq)this.billLoading=false;}
  }
  @action billSearchInput(e){this.billQuery=e.target.value;}
  @action billSearch(e){e.preventDefault();if(this.locked)return;this.billAppliedQuery=this.billQuery.trim();this.billIds=[];this.clearBillDetail();this.fetchBillBoard(1);}
  @action billChangeFilter(filter){if(this.locked)return;this.billFilter=filter;this.billAppliedQuery=this.billQuery.trim();this.billIds=[];this.clearBillDetail();this.fetchBillBoard(1);}
  @action billPage(delta){if(this.locked)return;this.billIds=[];this.clearBillDetail();this.fetchBillBoard((this.billBoard?.page||1)+delta);}
  @action billReload(){if(!this.locked)this.fetchBillBoard(this.billBoard?.page||1);}
  @action billCheck(id,e){if(this.billPayBlocked||!this.billVisible0410.some(v=>v.id===id&&v.canPay))return;this.billIds=e.target.checked?[...new Set([...this.billIds,id])]:this.billIds.filter(x=>x!==id);}
  @action billSelect(all){if(!this.billPayBlocked)this.billIds=all?this.billVisible0410.filter(v=>v.canPay).map(v=>v.id):[];}
  @action openBillPay(row=null){if(this.billPayBlocked)return;const rows=row?[row]:this.billChosen;if(rows.length)this.openForm("batch_pay",rows);}
  @action async toggleBillDetail(id){
    if(this.billDetailId!==null&&String(this.billDetailId)===String(id)){this.clearBillDetail();return;}
    await this.fetchBillDetail(id,1);
  }
  async fetchBillDetail(id,page){
    const seq=++this.billDetailSeq,pond=this.pondId;
    this.billDetailId=String(id);this.billDetail=null;this.billDetailLoading=true;this.billDetailError="";
    try{const b=await ajax(this.path+"/billing/"+encodeURIComponent(id)+".json",{data:{page:Number(page)}});
      if(!this.isDestroying&&seq===this.billDetailSeq&&this.pondId===pond&&this.showSeats&&String(b.visit?.id)===String(id))this.billDetail=b;
    }catch(e){if(seq===this.billDetailSeq)this.billDetailError=e?.jqXHR?.responseJSON?.errors?.join(" · ")||e?.message||"Không tải được chi tiết hóa đơn.";}
    finally{if(seq===this.billDetailSeq)this.billDetailLoading=false;}
  }
  @action retryBillDetail(){if(this.billDetailId!==null)this.fetchBillDetail(this.billDetailId,1);}
  @action billHistoryPage(delta){if(this.billDetail)this.fetchBillDetail(this.billDetail.visit.id,this.billDetail.page+delta);}
  get billServiceVisit(){const id=this.billDetail?.visit?.id;return id!=null?this.data?.visits?.find(v=>String(v.id)===String(id)&&v.status==="open"):null;}
  get canAddBillService(){return !!this.billServiceVisit&&!this.archived&&this.moduleOn("services")&&this.canUseQuick("service")&&this.orderReady;}
  @action openBillService(){const v=this.billServiceVisit;if(this.locked||!v||!this.canAddBillService||this.form)return;this.selectSeat(v.seat);if(String(this.visit?.id)===String(v.id))this.openForm("add_services",null);}
  get billDetailGroups(){const lines=this.billDetail?.visit?.lines||[];return [["fishing","Tiền ca câu"],["event_fee","Phí chương trình"],["service","Dịch vụ phát sinh"],["fish_sale","Bán lẻ cá"]].map(([kind,label])=>({kind,label,rows:lines.filter(l=>l.kind===kind).map(l=>({...l,total:money(l.unit_price*l.quantity),unitLabel:money(l.unit_price)}))})).filter(g=>g.rows.length);}
  get billRewardRows(){return (this.billDetail?.rewards?.entries||[]).map(r=>({...r,images:imageLinks(r,this.path),canSettle:this.canSettleReward&&!!r.claim_id,time:stamp(r.at),amountLabel:money(r.amount),offsetLabel:money(r.offset),cashLabel:money(r.cash),methodLabel:methodLabel(r.method)}));}
  get billRewardMetrics(){return this.rewardMetrics(this.billDetail?.rewards);}
  get billDetailSummary(){const v=this.billDetail?.visit;if(!v)return [];return [["Tổng hóa đơn",v.subtotal,"blue"],["Đã thu",v.paid_amount,"green"],["Cấn trừ thưởng",v.award_credit,"purple"],["Cọc đã thu",v.deposit_credit,"purple"],["Cấn tiền cá",v.fish_credit,"purple"],["Giảm giá",v.discount,"purple"],["Điều chỉnh nợ",v.debt_waiver,"purple"],["Còn phải thu",v.balance,v.balance>0?"amber":"green"]].map(([label,val,tone])=>({label,value:money(val),tone:"sm-tone-"+tone}));}
  get billPaymentRows(){return (this.billDetail?.payments||[]).map(r=>({...r,images:imageLinks(r,this.path),actorLabel:actorLabel(r),time:stamp(r.paid_at),amountLabel:money(r.amount),methodLabel:payments.find(p=>p.value===r.payment_method)?.label}));}
  get billHistoryPrev(){return (this.billDetail?.page||1)>1;}
  get billHistoryNext(){return this.billDetail&&this.billDetail.page*50<this.billDetail.payment_count;}
  get releaseUnpaidForm(){return this.form?.op==="release_unpaid";}
  get groupPayForm(){return this.form?.op==="batch_pay";}
  get payViews(){return this.payRows.map(v=>({...v,amount:this.draft.amounts?.[v.id]??"",amountInput:moneyInput0411(this.draft.amounts?.[v.id]),balanceLabel:money(v.balance),remainingLabel:money(Math.max(0,v.balance-Number(this.draft.amounts?.[v.id]||0)))}));}
  get payTotal(){return this.payViews.reduce((sum,v)=>sum+Number(v.amount||0),0);}
  get payTotalLabel(){return money(this.payTotal);}
  get payRemainingLabel(){return money(Math.max(0,this.payRows.reduce((sum,v)=>sum+v.balance,0)-this.payTotal));}
  get payInvalid(){return !this.payRows.length||!Number.isSafeInteger(this.payTotal)||this.payTotal<=0||this.payViews.some(v=>!/^\d{1,15}$/.test(String(v.amount))||!Number.isSafeInteger(Number(v.amount))||Number(v.amount)>v.balance);}
  get payerChoices(){const rows=[...new Map([...(this.data?.visits||[]),...this.payRows].map(v=>[v.id,v])).values()];return [choice("","Người khác / Không ghi tên"),...rows.map(v=>choice(v.id,(v.guest_name||"Khách lẻ")+" · Ô "+v.seat+" · #"+v.id))];}
  @action changePayAmount(id,e){if(!this.locked){const a=editMoney0411(e.target,this.draft.amounts?.[id]);if(a!==null)this.draft={...this.draft,amounts:{...this.draft.amounts,[id]:a}};}}
  @action payAll(){if(!this.locked)this.draft={...this.draft,amounts:Object.fromEntries(this.payRows.map(v=>[v.id,String(v.balance)]))};}
  get saveBlocked(){return (this.rewardSetup0411&&this.draft.kind==="flip"&&(!this.draft.fish_type_id||Number(this.draft.amount)<=0))||this.locked||this.imageBusy||(this.receive0411&&!this.receiveClockValid0411)||(this.directPay0411&&this.directPayInvalid0411)||(this.compact0410&&this.timedCatch&&!this.validCatchTime0410)||(this.isClockEdit&&this.compact0410&&!this.validEditClock0410)||(this.quickReward&&(!this.draft.reward_rule_id||!this.quickRewardRule))||(this.rewardForm&&this.rewardInvalid)||(this.servicePicker&&this.cartEmpty)||(this.bulkForm&&this.bulkBlocked)||(this.groupPayForm&&this.payInvalid)||(this.form?.op==="release_unpaid"&&!this.draft.confirm_unpaid)||(this.closingForm&&(!this.closingPreview||!this.draft.confirmed));}
  get saveLabel(){return this.directPay0411?"Xác nhận thu "+money(this.draft.amount):this.rewardForm?"Xác nhận tặng quà / Rung":this.servicePicker?"Lưu dịch vụ · "+this.cartTotal:this.isReceive?(this.draft.tournament_id?"🏆 Xác nhận nhận ô thi đấu":"🎣 Xác nhận nhận ô"):this.groupPayForm?"Xác nhận thu "+this.payTotalLabel:this.bulkForm?"Xác nhận trả "+this.bulkSelected.length+" ô":this.closingForm?"Xác nhận chốt sổ":this.form?.op==="release_unpaid"?"Xác nhận trả ô chưa thanh toán":"Xác nhận lưu";}
  get bookingForm049(){return ["book","book_calendar"].includes(this.form?.op);}
  get expenseForm049(){return !this.embedded&&["add_expense","add_income"].includes(this.form?.op);}
  get bookingEndEstimate(){const p=this.plans.find(x=>String(x.id)===String(this.draft.plan_id));const start=Date.parse(this.draft.arrival_day+"T"+normalizeClock432(this.draft.arrival_clock)+"+07:00");return p&&Number.isFinite(start)?stamp(new Date(start+p.minutes*60000).toISOString()):"—";}
  get formStyle049(){return this.bookingForm049?"sm049-form sm049-booking":this.expenseForm049?"sm049-form "+(this.form.op==="add_expense"?"sm049-expense":"sm049-income"):this.quickReward?"sm049-form sm049-quick":"";}
  get seatActionForm(){return (this.form?.op==="fish_document"&&!!this.draft.visit_id)||["receive","book_calendar","hold","extend","move","edit_session","release","release_unpaid","checkout","edit_guest","save_customer","pay","add_service","add_services","record_catch","edit_catch","managed_catch","quick_reward","grant_visit_reward","claim_reward","settle_reward"].includes(this.form?.op);}
  get newSeatActionForm(){return this.seatActionForm&&!this.compact0411&&!this.compact0410&&!this.bookingForm049&&!this.expenseForm049&&!this.bulkForm&&!this.groupPayForm;}
  get overlayForm(){return this.seatActionForm||this.compact0411||this.bookingForm049||this.expenseForm049|| this.bulkForm||this.groupPayForm||(this.servicePicker)||this.rewardForm||this.quickReward||this.timedCatch||this.isClockEdit;}
  @action formKeyDown(e){if(!this.overlayForm)return;if(e.key==="Escape"&&!this.locked){e.preventDefault();this.closeForm();return;}if(e.key!=="Tab")return;const nodes=Array.from(e.currentTarget.querySelectorAll("button:not(:disabled),input:not(:disabled),select:not(:disabled),textarea:not(:disabled)")).filter(n=>!n.closest("[hidden]")&&n.getClientRects().length);if(!nodes.length)return;const first=nodes[0],last=nodes[nodes.length-1];if(e.shiftKey&&document.activeElement===first){e.preventDefault();last.focus();}else if(!e.shiftKey&&document.activeElement===last){e.preventDefault();first.focus();}}
  get formClass(){return this.receive0411||this.rewardSetup0411?"sm-reward-form":this.directPay0411?"sm-pay-form":this.bookingForm049||this.expenseForm049?"sm-reward-form":this.servicePicker?"sm-service-form":(this.rewardForm||this.quickReward||this.timedCatch||this.isClockEdit)?"sm-reward-form":this.bulkForm?"sm-bulk-form":this.closingForm?"sm-close-form":this.groupPayForm?"sm-pay-form":"";}
  get debtCustomer(){return (this.data?.customers||[]).find(c=>String(c.id)===String(this.draft.customer_id||this.selectedCalendar?.customer_id||this.booking?.customer_id));}
  get receiveDebt(){return this.isReceive&&this.debtCustomer?.debt>0;}
  get receiveDebtLabel(){return money(this.debtCustomer?.debt);}
  get historyManual(){return (this.history?.manual_debts||[]).map(r=>({...r,balanceLabel:money(r.balance),amountLabel:money(r.amount),paidLabel:money(r.paid),waivedLabel:money(r.waived),time:stamp(r.created_at)}));}
  get historyDebtEvents(){return (this.history?.debt_events||[]).map(r=>({...r,label:operationNames[r.operation],time:stamp(r.created_at),detail:auditDetail(r.details)}));}
  get oldDebtLabel(){return money(this.data?.old_debt);}
  @action toggleDebts(e){this.debtOnly=e.target.checked;}
  @tracked fishTypeQuery="";
  @tracked fishTypeState="";
  @action filterFishType(key,e){this[key]=e.target.value;}
  get filteredFishTypes(){const q=this.fishTypeQuery.trim().toLocaleLowerCase("vi");return this.fishTypes.filter(t=>(!q||t.name.toLocaleLowerCase("vi").includes(q))&&(!this.fishTypeState||(this.fishTypeState==="buy"?t.buy_active:t.stock_grams>0)));}
  get fishStockMetrics(){const rows=this.fishTypes;return [{label:"Tồn tráng",value:(rows.reduce((n,t)=>n+Number(t.stock_grams||0),0)/1000).toLocaleString("vi-VN")+" kg"},{label:"Giá vốn tồn tráng",value:money(rows.reduce((n,t)=>n+Number(t.stock_cost||0),0))},...(this.extension.dashboard_finance?.fish_receivable!=null?[{label:"Phải thu bán cá",value:money(this.extension.dashboard_finance.fish_receivable)},{label:"Phải trả mua/bồi cá",value:money(this.extension.dashboard_finance.fish_payable)}]:[])];}
  get fishTypes(){return (this.data?.fish_types||[]).map(t=>({...t,kgLabel:(t.stock_grams/1000).toLocaleString("vi-VN")+" kg",costLabel:money(t.stock_cost),avgLabel:money(t.stock_grams?Math.round(t.stock_cost*1000/t.stock_grams):0),buyLabel:money(t.buy_price),retailLabel:money(t.retail_price),wholesaleLabel:money(t.wholesale_price)}));}
  get fishForm(){return this.form?.op==="fish_document";}
  get fishKind(){return fishLabels[this.draft.kind]||"Phiếu cá";}
  get fishModeChoices(){return (this.draft.kind==="buy"?["trang","lake"]:this.draft.kind==="sell"?["retail","wholesale"]:this.draft.kind==="adjust"?["loss","lake","count_up","count_down"]:["lake"]).map(k=>choice(k,fishLabels[k]));}
  get fishPayChoices(){const kind=this.draft.kind;return kind==="adjust"?[choice("later","Không phát sinh tiền")]:[choice("later","Chưa thanh toán"),...payments,...(kind==="buy"&&this.draft.visit_id?[choice("offset","Cấn vào hóa đơn ô")]:[]),...(kind==="sell"&&this.draft.mode==="retail"&&this.draft.visit_id?[choice("invoice","Cộng hóa đơn ô")]:[])];}
  get fishTypesForForm(){return this.fishTypes.filter(t=>(t.catalog_active!==false||this.draft.kind==="adjust")&&(this.draft.kind!=="buy"||t.buy_active));}
  fishPrice(id){const t=this.fishTypes.find(t=>String(t.id)===String(id));return !t?0:this.draft.kind==="sell"?this.draft.mode==="wholesale"?t.wholesale_price:t.retail_price:this.draft.kind==="adjust"?0:t.buy_price;}
  newFishRow(){const id=this.fishTypesForForm[0]?.id||"";return {key:++this.fishSeq,fish_type_id:String(id),kg:"",price:this.fishPrice(id),count:""};}
  get fishRowViews(){return this.fishRows.map(r=>({...r,priceInput:r.price===""?"":Number(r.price).toLocaleString("en-US",{maximumFractionDigits:0}),linkCatch:this.inventoryEnabled&&this.draft.kind==="buy"&&!!this.draft.visit_id&&this.inventoryTypes.some(f=>String(f.id)===String(r.fish_type_id)&&f.inventory_ready),options:this.fishTypesForForm.map(t=>({...t,selected:String(t.id)===String(r.fish_type_id)})),amount:money(Math.floor((Math.round(Number(String(r.kg).replace(",","."))*1000)*Number(r.price)+500)/1000)||0)}));}
  get fishComputed(){return this.draft.kind==="adjust"?0:this.fishRows.reduce((n,r)=>n+(Math.floor((Math.round(Number(String(r.kg).replace(",","."))*1000)*Number(r.price)+500)/1000)||0),0)+Number(this.draft.extra||0);}
  get fishTotalLabel(){return money(this.draft.kind==="sell"&&this.draft.final_total!==""?Number(this.draft.final_total):this.fishComputed);}
  @action openFish(kind,fromSeat){this.openForm("fish_document",{kind:kind==="retail"||kind==="wholesale"?"sell":kind,mode:kind==="retail"||kind==="wholesale"?kind:null,visit_id:fromSeat?this.visit?.id:null});}
  @action addFishRow(){if(this.fishRows.length<50)this.fishRows=[...this.fishRows,this.newFishRow()];}
  @action removeFishRow(id){if(this.fishRows.length>1)this.fishRows=this.fishRows.filter(r=>r.key!==id);}
  @action fishPriceInput(id,e){const raw=editMoney0411(e.target,this.fishRows.find(r=>r.key===id)?.price);if(raw!==null)this.fishField(id,"price",{target:{value:raw}});}
  @action fishField(id,key,e){this.fishRows=this.fishRows.map(r=>r.key!==id?r:{...r,[key]:e.target.value,...(key==="fish_type_id"?{price:this.fishPrice(e.target.value)}:{})});}
  fishDocRows(rows){return (rows||[]).map(r=>({...r,actorLabel:actorLabel(r),label:fishLabels[r.kind]+" · "+(fishLabels[r.mode]||""),time:stamp(r.occurred_at||r.created_at),totalLabel:money(r.total),originalLabel:money(r.original_total),costLabel:money(r.cost),paidLabel:money(r.cash_settled),offsetLabel:money(r.offset_amount),invoiceLabel:money(r.invoice_amount),balanceLabel:money(r.balance),hasDebt:r.balance>0,settlementRows:(r.settlements||[]).map(x=>({...x,actorLabel:actorLabel(x),time:stamp(x.created_at),amountLabel:money(x.amount),methodLabel:payments.find(p=>p.value===x.method)?.label||({offset:"Cấn tiền cá",invoice:"Hóa đơn ô"})[x.method]||x.method})),lines:(r.items||[]).map(x=>({...x,display:r.occurred_at?x.name+" · "+(x.count?x.count+" con · ":"")+(x.grams==null?"Chưa cân":(x.grams/1000).toLocaleString("vi-VN")+" kg")+" · "+money(x.value):x.name+" · "+(x.grams/1000).toLocaleString("vi-VN")+" kg × "+money(x.price)+" = "+money(x.value)}))}));}
  get fishDocuments(){return this.fishDocRows(this.data?.fish_documents);}
  get fishOpen(){return this.fishDocRows(this.data?.fish_open_documents);}
  get fishHistory(){return this.fishDocRows(this.business?.fish_documents);}
  get closures(){return (this.data?.day_closes||[]).map(r=>({...r,received:money(r.snapshot?.cash?.received),spent:money(r.snapshot?.cash?.cash_expense),net:money(r.snapshot?.cash?.cash_net),debt:money(r.snapshot?.old_debt),time:stamp(r.created_at)}));}
  get closingForm(){return this.form?.op==="close_day";}
  get closingDebtLabel(){return money(this.closingPreview?.old_debt);}
  get closingPreview(){const b=this.business;return b&&b.from===this.draft.day&&b.to===this.draft.day?b:null;}
  @action async previewClose(){if(!this.draft.day)return;this.bizFrom=this.draft.day;this.bizTo=this.draft.day;await this.loadBusiness(1);}
  get businessSummary(){const b=this.business;if(!b)return [];return [["Thực thu",money(b.cash.received)],["Thực chi",money(b.cash.cash_expense)],["Thu trừ chi",money(b.cash.cash_net)],["Giá trị phát sinh",money(b.period_billed)],["Tiền ca",money(b.fishing)],["Dịch vụ",money(b.service)],["Bán cá vào hóa đơn",money(b.fish_invoices)],["Lượt khách",b.visits],["Khách quen",b.known_customers],["Khách quay lại",b.returning_customers],["Nợ lượt đã trả ô",money(b.old_debt)],["Còn thu lượt đang câu",money(b.open_debt)],["Phải thu bán cá",money(b.fish_receivable)],["Phải trả mua/bồi cá",money(b.fish_payable)],["Chênh lệch bán cá - giá vốn",money(b.fish_sale_gross)]].map(([label,value])=>({label,value,tone:metricTone(label)}));}
  get businessPrimary(){return this.businessMetricGroups.slice(0,1);}
  get businessSecondary(){return this.businessMetricGroups.slice(1);}
  get reportPrimary(){return this.reportMetricGroups.slice(0,1);}
  get reportSecondary(){return this.reportMetricGroups.slice(1);}
  get financePrimary(){const rows=this.financeSummary;return [0,1,2,15,21,8].map(i=>rows[i]).filter(Boolean);}
  get financeSecondary(){return this.financeSummary.filter((_,i)=>![0,1,2,15,21,8].includes(i));}
  get businessMetricGroups(){const rows=this.businessSummary;return [{label:"💵 Dòng tiền và giá trị phát sinh",rows:rows.slice(0,4)},{label:"🎣 Cơ cấu giá trị hóa đơn",rows:rows.slice(4,7)},{label:"👥 Khách & lượt câu",rows:rows.slice(7,10)},{label:"⏳ Công nợ hiện tại & cá",rows:rows.slice(10)}];}
  get businessStaff(){return (this.business?.staff_totals||[]).map(r=>({...r,label:actorLabel(r),receivedLabel:money(r.received),spentLabel:money(r.spent),netLabel:money(r.net)}));}
  get businessPeak(){return (this.business?.peak_hours||[]).map(r=>({...r,label:String(r.hour).padStart(2,"0")+":00 – "+String(r.hour).padStart(2,"0")+":59"}));}
  get previousCash(){const x=this.business?.previous_cash;if(!x)return null;return {from:x.from,to:x.to,received:money(x.received),spent:money(x.spent),net:money(x.net),change:money((this.business.cash?.cash_net||0)-x.net)};}
  get businessFinanceCSV(){return this.path+"/finance.csv?"+new URLSearchParams({from:this.business?.from||this.bizFrom,to:this.business?.to||this.bizTo}).toString();}
  get reportMetricGroups(){const rows=this.reportSummary;return [{label:"💵 Dòng tiền thực tế",rows:[rows[0],rows[15],rows[16]].filter(Boolean)},{label:"⬇ Nguồn thu",rows:rows.slice(1,3)},{label:"🧾 Giá trị lượt đã đóng",rows:rows.slice(3,7)},{label:"⚖ Cấn trừ, cọc & giảm giá",rows:rows.slice(7,12)},{label:"💳 Phương thức ghi nhận",rows:rows.slice(12,15)}];}
  @tracked reportKind049="all";
  @tracked reportQuery049="";
  @action reportKindChange(e){this.reportKind049=e.target.value;}
  @action reportQueryChange(e){this.reportQuery049=e.target.value;}
  get reportShowIncome(){return ["all","income"].includes(this.reportKind049);}
  get reportShowExpense(){return ["all","expense"].includes(this.reportKind049);}
  get reportShowReceipt(){return ["all","receipt"].includes(this.reportKind049);}
  reportSearch049(rows){return rows.filter(r=>matches(this.reportQuery049,[r.name,r.visit_id,r.id,r.seat,r.guest_name,r.actorLabel,r.methodLabel,r.note].filter(x=>x!=null).join(" ")));}
  get reportPayments049(){return this.reportSearch049(this.paymentRows);}
  get reportIncomes049(){return this.reportSearch049(this.reportIncomes);}
  get reportExpenses049(){return this.reportSearch049(this.expenses);}
  get reportReceipts049(){return this.reportSearch049(this.receipts);}
  get businessChartRows(){return this.businessDaily.map(r=>({...r,shortDay:r.day.slice(8)+"/"+r.day.slice(5,7),tooltip:r.day+" · Thu "+r.receivedLabel+" · Chi "+r.expenseLabel}));}
  get invoiceMix(){const b=this.business;if(!b)return [];const rows=[["Tiền ca",b.fishing],["Dịch vụ",b.service],["Bán cá vào hóa đơn",b.fish_invoices]];const total=rows.reduce((n,[,v])=>n+Math.max(0,Number(v)||0),0);return rows.map(([label,v])=>({label,value:money(v),percent:total?Math.max(0,Number(v)||0)/total*100:0}));}
  get businessDaily(){const rows=this.business?.daily||[],max=Math.max(1,...rows.map(r=>Math.max(r.received,r.expense)));return rows.map(r=>({...r,receivedLabel:money(r.received),expenseLabel:money(r.expense),netLabel:money(r.received-r.expense),inBar:r.received*100/max,outBar:r.expense*100/max}));}
  @action bizMonth(){this.bizTo=localTime(this.now).slice(0,10);this.bizFrom=this.bizTo.slice(0,8)+"01";this.loadBusiness(1);}
  get businessServiceBars(){return barRows(this.business?.services||[],"quantity");}
  get businessSeatBars(){return barRows(this.business?.seats||[],"count");}
  get businessFish(){return (this.business?.fish_summary||[]).map(r=>({...r,label:fishLabels[r.kind]+" · "+(fishLabels[r.mode]||""),kg:(r.grams/1000).toLocaleString("vi-VN")+" kg",amount:money(r.total),costLabel:money(r.cost)}));}
  @tracked bizQuery="";
  @tracked bizAuditSize="50";
  @tracked bizCategory="";
  get bizCategories(){return [choice("","Tất cả nhóm"),choice("visit","Lượt câu"),choice("fish","Cá & tồn"),choice("reward","Rung / Quà"),choice("finance","Tài chính"),choice("service","Dịch vụ"),choice("settings","Thiết lập")];}
  get bizOperations(){return [choice("","Tất cả thao tác"),...Object.entries(operationNames).map(([id,n])=>choice(id,n))];}
  get bizActors(){return [choice("","Tất cả tài khoản"),...(this.business?.audit_actors||[]).map(r=>choice(r.id,r.name?"@"+r.name:"ID "+r.id))];}
  get businessAudit(){return (this.business?.audits||[]).map(r=>auditView(r,this.path));}
  get auditGroups(){const groups={};for(const r of this.businessAudit)(groups[r.day]||=[]).push(r);return Object.entries(groups).map(([day,rows])=>({day,rows}));}
  get bizAuditPrev(){return (this.business?.audit_page||1)>1;}
  get bizAuditNext(){return this.business&&this.business.audit_page*this.business.audit_size<this.business.audit_total;}
  @action bizAuditPage(delta){this.loadBusiness(this.business?.page||1,(this.business?.audit_page||1)+delta);}
  @action bizAuditField(key,e){this[key]=e.target.value;}
  @action applyAudit(){this.loadBusiness(this.business?.page||1,1);}
  get businessBookings(){return (this.business?.bookings||[]).map(r=>({...r,time:stamp(r.arrival_at),deposit:money(r.deposit_amount),label:{reserved:"Đã đặt",checked_in:"Đã nhận",cancelled:"Đã hủy"}[r.status]||r.status}));}
  get businessPrev(){return (this.business?.page||1)>1;}
  get businessNext(){const b=this.business;return b&&b.page*50<Math.max(b.fish_total,b.booking_total);}
  @action bizField(k,e){this[k]=e.target.value;this.business=null;}
  @action bizPeriod(days){const now=Date.now()+this.clockOffset;this.bizTo=localTime(now).slice(0,10);this.bizFrom=localTime(now-(days-1)*86400000).slice(0,10);this.loadBusiness(1);}
  @action async loadBusiness(page=1,auditPage=1){if(this.locked)return;this.busy=true;this.error="";try{this.business=await ajax(this.path+"/business.json",{data:{from:this.bizFrom,to:this.bizTo,page,audit_page:auditPage,audit_size:this.bizAuditSize,category:this.bizCategory||undefined,q:this.bizQuery,actor:this.bizActor||undefined,operation:this.bizOperation||undefined}});}catch(e){this.setError(e);}finally{this.busy=false;}}
  @action bizPage(delta){this.loadBusiness((this.business?.page||1)+delta);}
  @action async deleteEmptyPond(){if(this.locked||!window.confirm("Chỉ xóa được hồ hoàn toàn trống. Xác nhận xóa vĩnh viễn?"))return;this.busy=true;try{const r=await ajax(this.path+".json",{type:"DELETE",data:{confirm:true}});this.ponds=r.ponds;this.data=null;this.pondId="";this.reset();this.notice="Đã xóa hồ trống.";}catch(e){this.setError(e);}finally{this.busy=false;}}
  get showFish(){return this.tab==="fish";}
  get showBusiness(){return this.tab==="business";}
  get fishSaleLines(){return this.visibleLines.filter(l=>l.kind==="fish_sale");}
  get depositLabel(){return money(this.visit?.deposit_credit);}
  get fishCreditLabel(){return money(this.visit?.fish_credit);}
  get waiverLabel(){return money(this.visit?.debt_waiver);}
  get profile(){return this.data?.profile;}
  get path(){return BASE+"/ponds/"+encodeURIComponent(this.pondId);}

  get extension(){return this.data?.extension||{};}
  get isOwner(){return this.extension.owner!==false;}
  get settingsReady(){return this.extension.owner===true&&["0.4.6","0.4.7","0.4.8","0.4.9","0.4.9.1","0.4.10","0.4.11","0.4.12","0.4.13","0.4.14","0.4.15","0.4.16","0.4.17","0.4.19","0.4.20","0.4.21","0.4.22"].includes(this.extension.release)&&!!this.extension.enabled&&Array.isArray(this.extension.members)&&Array.isArray(this.extension.nav)&&Array.isArray(this.extension.quick);}
  get settingsLocked(){return this.locked||this.archived||!this.settingsReady;}
  get members(){return (this.extension.members||[]).map(r=>({...r,levelLabel:this.extension.levels?.[r.level]?.label||"Tùy chỉnh",permissionLabel:(r.permissions||[]).map(k=>k==="full_read"?"Xem toàn bộ":k==="operational_read"?"Xem ô đang hoạt động và bảng giá":operationNames[k]||k).join(" · ")||"Chưa cấp thao tác"}));}
  get memberLimit(){return this.members.length>=10;}
  get memberAddBlocked(){return this.settingsLocked||this.memberLimit;}
  get limitedStaff(){return !!this.data?.staff_limited;}
  moduleOn(key){return this.extension.enabled?.[key]??!["inventory","flip","ring","overview"].includes(key);}
  get showInventory(){return this.tab==="inventory";}
  get inventoryEnabled(){return this.moduleOn("inventory");}
  // Daily catch history is a normal seat operation, not an inventory feature.
  // Preserve the optional overview switch for ponds with reporting disabled;
  // recorded history must remain readable even when reporting is turned off.
  get showOverview(){return !this.limitedStaff&&!!this.extension.daily_log&&(["0.4.17","0.4.19","0.4.20","0.4.21","0.4.22"].includes(this.extension.release)||this.moduleOn("catch")||this.moduleOn("overview")||Number(this.extension.daily_log.total)>0);}
  get showBookingAdd(){return this.moduleOn("booking");}
  get showBulkAdd(){return this.moduleOn("bulk");}
  get showCloseAdd(){return this.moduleOn("close");}
  get showFlip(){return this.moduleOn("flip");}
  get showRing(){return this.moduleOn("ring");}
  get nav(){const order=this.extension.nav||tabs.map(([id])=>id);return order.filter(id=>navCore.includes(id)||!this.extension.hidden_nav?.includes(id)).filter(id=>this.isOwner||id!=="settings").filter(id=>(id!=="inventory"||this.inventoryEnabled||this.extension.claims?.length||this.extension.movements?.length)&&(id==="inventory"||this.moduleOn(id)||["seats","settings"].includes(id)||(id==="fish"&&this.data?.fish_open_documents?.length)||(id==="customers"&&this.data?.old_debt>0))).map(value=>({value,label:tabs.find(t=>t[0]===value)?.[1],active:this.tab===value,icon:navStyles[value]?.[0],tone:"sm-nav-"+(navStyles[value]?.[1]||"gray")}));}
  get settingFeatures(){return this.settingsTab==="features";}
  get settingLayout(){return this.settingsTab==="layout";}
  get settingMembers(){return this.settingsReady&&this.settingsTab==="members";}
  get settingCatalog(){return this.settingsReady&&this.settingsTab==="catalog";}
  get settingPond(){return this.settingsTab==="pond"||!this.settingsReady;}
  get settingsSections(){return [["pond","⚙ Thông tin & giá ca"],["catalog","🐟 Danh mục cá"],["features","⚡ Bật / tắt chức năng"],["layout","▦ Sắp xếp & hiển thị"],["members","👥 Chia sẻ quyền"]].map(([id,label])=>({id,label,active:this.settingsTab===id}));}
  @action switchSetting(id){this.settingsTab=id;}
  @action settingQuery(e){this.moduleQuery=e.target.value;}
  get moduleSections(){return moduleGroups.map(([label,keys])=>({label,rows:this.moduleRows.filter(r=>keys.includes(r.key)&&matches(this.moduleQuery,r.label))})).filter(g=>g.rows.length);}
  get moduleRows(){return Object.entries(moduleLabels).map(([key,label])=>({key,label,enabled:this.moduleOn(key)}));}
  layoutRow(id,i,a,group){const isNav=group==="nav",core=(isNav?navCore:quickCore).includes(id),hidden=!core&&!!this.extension["hidden_"+group]?.includes(id);
    const icon=isNav?navStyles[id]?.[0]:quickIcons[id], tone=isNav?navStyles[id]?.[1]:quickTone[id];
    const available=isNav?(id==="inventory"?this.inventoryEnabled||!!this.extension.claims?.length||!!this.extension.movements?.length:core||this.moduleOn(id)||(id==="fish"&&!!this.data?.fish_open_documents?.length)||(id==="customers"&&this.data?.old_debt>0)):(!quickModule[id]||this.moduleOn(quickModule[id]));
    return {id,group,index:i+1,label:isNav?tabs.find(t=>t[0]===id)?.[1]:quickText(id),icon,tone:"sm-btn-"+tone,rowTone:"sm-layout-"+tone,first:i===0,last:i===a.length-1,hidden,core,shown:!hidden,available,upDisabled:this.settingsLocked||i===0,downDisabled:this.settingsLocked||i===a.length-1,visibilityDisabled:this.settingsLocked||core,status:core?"Luôn giữ":hidden?"Đã ẩn":available?"Đang hiện":"Nghiệp vụ đang tắt"};}
  get navOrder(){return (this.extension.nav||tabs.map(t=>t[0])).map((id,i,a)=>this.layoutRow(id,i,a,"nav"));}
  get quickOrder(){return (this.extension.quick||Object.keys(quickLabels)).map((id,i,a)=>this.layoutRow(id,i,a,"quick"));}
  @action toggleQuick(r){if(!r.core)this.extensionCommand("save_quick_visibility",{key:r.id,hidden:!r.hidden});}
  get quickPreview(){return this.quickOrder.filter(r=>!r.hidden&&r.available&&(this.embedded||r.id!=="weigh"));}
  get navPreview(){return this.navOrder.filter(r=>!r.hidden&&r.available).map(r=>({...r,tone:"sm-nav-"+navStyles[r.id]?.[1]}));}
  get layoutNav(){return this.layoutSection==="nav";}
  get layoutRows(){return this.layoutSection==="nav"?this.navOrder:this.quickOrder;}
  get layoutPreview(){return this.layoutSection==="nav"?this.navPreview:this.quickPreview;}
  get layoutSections(){return [["nav","Phân hệ"],["quick","Nút điều hành"]].map(([id,label])=>({id,label,active:id===this.layoutSection}));}
  @action switchLayout(id){this.layoutSection=id;this.dragLayout=null;}
  @action saveLayout(group,order,hidden){this.extensionCommand("save_layout",{group,order,hidden});}
  @action toggleLayout(r){if(r.core||this.settingsLocked)return;if(r.group==="quick")return this.toggleQuick(r);const rows=this.navOrder;const hidden=rows.filter(x=>x.id===r.id?!x.hidden:x.hidden).map(x=>x.id);this.saveLayout("nav",rows.map(x=>x.id),hidden);}
  @action showAllLayout(){this.saveLayout(this.layoutSection,this.layoutRows.map(r=>r.id),[]);}
  @action resetLayout(){const group=this.layoutSection;this.saveLayout(group,group==="nav"?tabs.map(r=>r[0]):Object.keys(quickLabels),[]);}
  @action beginLayoutDrag(r,e){if(this.settingsLocked){e.preventDefault();return;}this.dragLayout={group:r.group,id:r.id};if(e.dataTransfer){e.dataTransfer.effectAllowed="move";e.dataTransfer.setData("text/plain",r.id);}}
  @action allowLayoutDrop(e){if(this.dragLayout&&!this.settingsLocked)e.preventDefault();}
  @action endLayoutDrag(){this.dragLayout=null;}
  @action dropLayout(r,e){e.preventDefault();const from=this.dragLayout;this.dragLayout=null;if(!from||this.settingsLocked||from.group!==r.group||from.id===r.id)return;const order=this.layoutRows.map(x=>x.id),i=order.indexOf(from.id),j=order.indexOf(r.id);if(i<0||j<0)return;order.splice(i,1);order.splice(j,0,from.id);this.extensionCommand("order_modules",{group:r.group,order});}
  canUseQuick(id){if(this.isOwner)return true;const p=this.extension.permissions||[];if(["report","weigh"].includes(id))return p.includes("record_catch")||p.includes("managed_catch");if(["buy","sell"].includes(id))return p.includes("fish_document");if(id==="history")return p.includes("full_read");if(["flip","ring"].includes(id))return p.includes("full_read")&&p.includes("managed_catch")&&p.includes("claim_reward");return p.includes(quickOp[id]);}
  get customQuick(){return ["0.4.6","0.4.7","0.4.8","0.4.9","0.4.9.1","0.4.10","0.4.11","0.4.12","0.4.13","0.4.14","0.4.15","0.4.16","0.4.17","0.4.19","0.4.20","0.4.21","0.4.22"].includes(this.extension.release)||(!this.embedded&&(this.extension.owner===false||Object.keys(quickModule).some(k=>!["flip","ring"].includes(k)&&!this.moduleOn(quickModule[k]))||this.showFlip||this.showRing||this.quickOrder.map(r=>r.id).join()!==Object.keys(quickLabels).join()));}
  get quickActions(){return this.quickPreview.filter(r=>!["buy","sell","weigh"].includes(r.id)&&this.canUseQuick(r.id)&&(!this.embedded||this.currentProgramVisit||!["flip","ring","reward"].includes(r.id))).map(r=>({...r,label:this.visit?.tournament_active&&r.id==="reward"?"Rung / quà ngoài giải":r.label,tone:"sm-btn-"+quickTone[r.id],disabled:this.locked||this.archived||(!this.isOwner&&this.visit?.tournament_active&&["flip","ring"].includes(r.id))||(!this.isOwner&&quickOp[r.id]&&!this.extension.permissions?.includes(quickOp[r.id]))||(r.id==="service"&&!this.orderReady)||(r.id==="extend"&&!this.receiveReady)||(r.id==="move"&&(!this.canMoveVisit||!this.moveChoices.length))||(r.id==="pay"&&!this.hasBalance)||(["report","weigh"].includes(r.id)&&!this.currentProgramVisit)}));}
  @action runQuick(id){if(id==="report"||id==="weigh")return this.openCatch();if(id==="history")return this.toggleHistory();if(id==="buy"||id==="sell")return this.openFish(id,true);if(id==="flip"||id==="ring"){if(this.visit?.tournament_active&&(!this.isOwner||!this.currentProgramVisit)){this.error="Chỉ chủ hồ ghi thưởng cá đã báo của giải hiện tại.";return;}return this.openForm("quick_reward",{kind:id});}this.openForm(quickOp[id]);}
  @action async extensionCommand(op,payload){if(this.settingsLocked)return;if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;this.reset();this.pending=makeRequest(op,payload,this.profile.revision,newKey());await this.sendPending();}
  @action toggleModule(r){if(this.settingsLocked)return;this.extensionCommand("save_modules",{module:r.key,enabled:!r.enabled});}
  @action orderItem(group,id,delta){const order=(group==="nav"?this.navOrder:this.quickOrder).map(r=>r.id);const pos=order.indexOf(id),to=pos+delta;if(pos<0||to<0||to>=order.length)return;[order[pos],order[to]]=[order[to],order[pos]];this.extensionCommand("order_modules",{group,order});}
  @action resetOrder(group){this.extensionCommand("order_modules",{group,order:group==="nav"?tabs.map(r=>r[0]):Object.keys(quickLabels)});}
  @action revokeMember(r){if(window.confirm("Thu hồi ngay quyền của @"+r.username+"?"))this.extensionCommand("remove_member",{member_id:r.id});}
  get inventoryTypes(){return (this.extension.types||[]).map(r=>({...r,catalog_group:r.catalog_group||inferGroup(r.name),unitLabel:r.tracking_unit==="head"?"Số con":"Khối lượng (kg)",lakeLabel:r.inventory_ready?unitsLabel(r.lake,r.tracking_unit):"Chưa đối soát",trangLabel:r.inventory_ready?unitsLabel(r.trang,r.tracking_unit):"Chưa đối soát",lastStock:stamp(r.last_stock),pendingLabel:unitsLabel(r.pending_units,r.tracking_unit),low:r.inventory_ready&&r.lake<=r.low_stock}));}
  get inventoryChoices(){return this.inventoryTypes.filter(r=>r.inventory_ready&&r.catalog_active!==false).map(r=>choice(r.id,r.name+" · "+r.unitLabel));}
  get inventoryAllChoices(){return this.inventoryTypes.filter(r=>r.catalog_active!==false).map(r=>choice(r.id,r.name));}
  get editCatchChoices(){return [choice("","Chưa ghi loại / loại khác"),...this.inventoryTypes.map(f=>choice(f.id,f.name+(f.catalog_active===false?" · Đã ngừng":"")))];}
  get catalogChoices(){return [choice("","Chưa ghi loại / loại khác"),...this.inventoryAllChoices.filter(o=>this.isOwner||this.extension.permissions?.includes("managed_catch")||!this.inventoryEnabled||!this.inventoryTypes.find(f=>String(f.id)===o.value)?.inventory_ready)];}
  get fishGroupRows(){return this.extension.fish_groups??fishGroups.map(([id,name])=>({id,name,color:({black:"purple",carp:"blue",grass:"green",other:"gray"})[id]}));}
  get catalogGroups(){let index=0;const groups=this.fishGroupRows;const orphan=this.inventoryTypes.filter(f=>!groups.some(g=>g.id===f.catalog_group));return [...groups,...(orphan.length?[{id:"",name:"Chưa phân nhóm",color:"gray"}]:[])].map(g=>({...g,label:g.name,newFish:{catalog_group:g.id},ringRows:this.ringRules.filter(r=>(r.fish_group_ids||[]).includes(g.id)),tone:"sm-tone-"+g.color,newRing:{kind:"ring",fish_group_ids:[g.id]},rows:this.inventoryTypes.filter(f=>g.id?f.catalog_group===g.id:orphan.some(x=>x.id===f.id)).map(f=>({...f,index:++index,newFlip:{kind:"flip",fish_type_id:f.id},flipRows:this.rewardRules.filter(r=>r.kind==="flip"&&r.fish_type_id===f.id)}))}));}
  @action removeFishGroup(g){if(window.confirm("Xóa nhóm "+g.name+"? Nhóm còn cá hoặc khuyên sẽ được bảo vệ."))this.extensionCommand("delete_fish_group",{group_id:g.id});}
  @action removeFish(f){if(window.confirm("Xóa "+f.name+"? Nếu có lịch sử, chỉ ngừng sử dụng."))this.extensionCommand("delete_fish_catalog",{fish_type_id:f.id});}
  @action moveFishGroup(id,delta){const order=this.fishGroupRows.map(g=>g.id),i=order.indexOf(id),j=i+delta;if(i<0||j<0||j>=order.length)return;[order[i],order[j]]=[order[j],order[i]];this.extensionCommand("order_fish_group",{order});}
  @action removePlan(p){if(window.confirm("Xóa ca "+p.name+"? Ca đã dùng sẽ chỉ ngừng bán."))this.extensionCommand("delete_plan",{plan_id:p.id});}
  @action removePlanGroup(g){if(window.confirm("Xóa nhóm "+g.name+"? Các ca trong nhóm chuyển về Chưa phân nhóm."))this.extensionCommand("delete_plan_group",{group_id:g.id});}
  get fishGroupChoices(){return this.fishGroupRows.map(g=>choice(g.id,g.name));}
  get catchIsManaged(){return this.form?.op==="record_catch"&&this.inventoryEnabled&&this.chosenInventoryType?.inventory_ready;}
  get planGroupChoices(){return [choice("","Chưa phân nhóm"),...(this.data?.plan_groups||[]).map(g=>choice(g.id,g.name))];}
  get planGroupFilters(){return [{value:"all",label:"Tất cả nhóm",selected:this.planGroupFilter==="all"},...(this.data?.plan_groups||[]).map(g=>({value:String(g.id),label:g.name,selected:this.planGroupFilter===String(g.id)})),{value:"",label:"Chưa phân nhóm",selected:this.planGroupFilter===""}];}
  get groupedPlans(){return [...(this.data?.plan_groups||[]),{id:"",name:"Chưa phân nhóm",color:"gray"}].filter(g=>this.planGroupFilter==="all"||String(g.id)===this.planGroupFilter).map(g=>{const rows=this.plans.filter(p=>String(p.group_id||"")===String(g.id)&&matches(this.planQuery,p.name)&&(this.planStatus===""||(this.planStatus==="active")===p.active));return {...g,newPlan:{group_id:g.id},tone:"sm-category-"+g.color,rows,initialOpen:Boolean(g.id||rows.length)};});}
  @action togglePlanSale(p){if(this.locked)return;this.extensionCommand("save_plan",{id:p.id,name:p.name,minutes:p.minutes,price:p.price,group_id:p.group_id||"",active:!p.active});}
  @action planFilter(key,e){this[key]=e.target.value;}
  @action movePlan(id,delta){const ids=this.plans.map(p=>p.id),i=ids.indexOf(id),j=i+delta;if(i<0||j<0||j>=ids.length)return;[ids[i],ids[j]]=[ids[j],ids[i]];this.extensionCommand("order_plan",{order:ids});}
  @action movePlanGroup(id,delta){const ids=(this.data?.plan_groups||[]).map(g=>g.id),i=ids.indexOf(id),j=i+delta;if(i<0||j<0||j>=ids.length)return;[ids[i],ids[j]]=[ids[j],ids[i]];this.extensionCommand("order_plan",{group:"groups",order:ids});}
  get levelChoices(){return [choice("custom","Tùy chỉnh"),...Object.entries(this.extension.levels||{}).map(([id,r])=>choice(id,"Level "+id+" · "+r.label))];}
  get operationalStaff(){return this.data?.operational_staff;}
  get cashStaff(){return this.data?.cash_staff;}
  get limitedQuick(){return this.quickActions.filter(r=>!["history","flip","ring","reward","buy","sell"].includes(r.id));}
  get limitedCanReceive(){return this.operationalStaff&&this.extension.permissions?.includes("receive")&&!this.visit;}
  get chosenInventoryType(){return this.inventoryTypes.find(r=>String(r.id)===String(this.draft.fish_type_id));}
  get headUnit(){return this.chosenInventoryType?.tracking_unit==="head";}
  get transferStockPreset(){return {stockKind:"transfer"};}
  get stockPreview(){const f=this.chosenInventoryType;if(!f||!["inventory_stock","inventory_reconcile"].includes(this.form?.op))return null;
    const unit=f.tracking_unit,convert=v=>unit==="head"?Number(v):Number(kgGrams(v)),before=Number(f.lake||0),trang=Number(f.trang||0);
    if(this.form.op==="inventory_reconcile"){const a=convert(this.draft.lake),b=convert(this.draft.trang);return {lakeBefore:unitsLabel(before,unit),lakeAfter:unitsLabel(a,unit),trangBefore:unitsLabel(trang,unit),trangAfter:unitsLabel(b,unit)};}
    const n=convert(this.draft.units);if(!Number.isFinite(n)||n<0)return null;
    return {lakeBefore:unitsLabel(before,unit),lakeAfter:unitsLabel(before+(this.draft.kind==="loss"?-n:n),unit),trangBefore:unitsLabel(trang,unit),trangAfter:unitsLabel(trang-(this.draft.kind==="transfer"?n:0),unit)};
  }
  get readyInventory(){return this.inventoryChoices.length>0;}
  get inventoryMovements(){return (this.invHistory?.movements||this.extension.movements||[]).map(r=>({...r,name:this.inventoryTypes.find(f=>f.id===r.fish_type_id)?.name||"Cá",label:stockLabels[r.kind]||r.kind,outcomeLabel:outcomeLabels[r.outcome]||"",quantityLabel:unitsLabel(r.units,r.unit),time:stamp(r.occurred_at),recorded:stamp(r.created_at),pending:r.kind==="catch"&&r.outcome==="pending",canVoid:r.kind==="catch"&&r.outcome!=="void",canReward:r.kind==="catch"&&r.outcome!=="void"}));}
  get invPrev(){return (this.invHistory?.page||1)>1;}
  get invNext(){return !!this.invHistory&&this.invHistory.page*100<this.invHistory.total;}
  @action invFilter(key,e){this[key]=e.target.value;this.invHistory=null;}
  @action async loadInventory(page=1){if(this.locked)return;this.busy=true;this.error="";try{this.invHistory=await ajax(this.path+"/inventory.json",{data:{from:this.invFrom,to:this.invTo,fish_type_id:this.invFish||undefined,page}});}catch(e){this.setError(e);}finally{this.busy=false;}}
  @action invPage(delta){this.loadInventory((this.invHistory?.page||1)+delta);}
  @action resetInv(){this.invHistory=null;this.invFish="";this.invFrom=localDate();this.invTo=localDate();}
  get invSpecies(){return [choice("","Tất cả"),...this.inventoryAllChoices].map(r=>({...r,selected:r.value===this.invFish}));}
  get stockStats(){const r=this.invHistory?.summary||this.extension.today;if(!r)return [];return [{label:"Lượt bồi từ ngoài",value:r.stock_external_entries??r.stock_entries},{label:"Lượt chuyển từ tráng",value:r.stock_transfer_entries??0},{label:"Trắm đen bồi",value:unitsLabel(r.stock_heads,"head")},{label:"Kg có ghi nhận",value:unitsLabel(r.stock_grams,"gram")},{label:"Lượt chưa ghi kg",value:r.unknown_weight},{label:"Chi phí bồi",value:money(r.stock_cost)},{label:"Đã thanh toán",value:money(r.stock_paid)}];}
  get rewardRules(){return (this.extension.rules||[]).map(r=>({...r,ring_total:Number(r.ring_lake||0)+Number(r.ring_store||0),scopeLabel:r.fish_type_id?(this.inventoryTypes.find(f=>f.id===r.fish_type_id)?.name||"Loại cá cũ"):(r.fish_group_ids||[]).map(id=>this.fishGroupRows.find(g=>g.id===id)?.name||id).join(", ")||"Mọi nhóm / dữ liệu cũ",sample:r.sample_image_id?this.path+"/images/"+r.sample_image_id:null,fishName:this.inventoryTypes.find(f=>f.id===r.fish_type_id)?.name||"Dùng chung",unitPriceLabel:r.schedule?.price_unit==="kg"?"/kg":r.kind==="flip"?"/con":"",amountLabel:money(r.amount),kindLabel:r.kind==="flip"?"Lật vợt":"Khuyên",rateName:r.kind==="flip"&&String(r.name).replace(/[,\s]/g,"")===String(r.amount)?"Giá lật vợt":r.name,from:stamp(r.schedule?.starts_at),to:stamp(r.schedule?.ends_at)}));}
  get rewardRuleGroups(){return ["flip","ring"].filter(k=>this.moduleOn(k)).map(k=>({id:k,title:k==="flip"?"↻ Bảng giá lật vợt":"◇ Khuyên trên cá",tone:k==="flip"?"sm-tone-teal":"sm-tone-purple",addLabel:k==="flip"?"+ Bảng giá":"+ Loại khuyên",species:[...this.inventoryTypes.map(f=>({id:f.id,name:f.name})),{id:null,name:"Dùng chung / dữ liệu cũ"}].map(f=>({...f,kind:k,fish_type_id:f.id,newRule:{kind:k,fish_type_id:f.id},rows:this.rewardRules.filter(r=>r.kind===k&&(r.fish_type_id||null)===f.id)})).filter(f=>f.id!==null||f.rows.length)}));}
  @action removeRewardRule(r){if(window.confirm("Xóa "+r.name+"? Bảng đã có lịch sử chỉ ngừng áp dụng."))this.extensionCommand("delete_reward_rule",{reward_rule_id:r.id});}
  get ringPreset(){return {kind:"ring"};}
  get ringRules(){return this.rewardRules.filter(r=>r.kind==="ring");}
  get ringHistory(){return (this.extension.ring_history||[]).map(r=>({...r,time:stamp(r.occurred_at),name:this.rewardRules.find(x=>x.id===r.reward_rule_id)?.name||"Khuyên",actionLabel:({add_lake:"Bổ sung vào hồ",add_store:"Nhập kho",attach:"Gắn lên cá",remove:"Thu về kho",lose_lake:"Mất trong hồ",lose_store:"Mất trong kho",returned:"Thả lại cả khuyên",reattached:"Gắn lại ngay"})[r.action]||r.action}));}
  get ringOutcomeChoices(){return [choice("","— Chọn tình trạng —"),choice("returned","Cá và khuyên thả lại hồ"),choice("reattached","Gắn lại khuyên ngay"),choice("remove","Tháo khuyên, thu về kho"),choice("lose_lake","Khuyên mang đi / mất")];}
  get selectedClaimRule(){return this.rewardRules.find(r=>String(r.id)===String(this.draft.reward_rule_id));}
  get openRewards(){return this.rewardClaims.filter(r=>r.canSettle);}
  get rewardClaims(){return (this.extension.claims||[]).map(r=>({...r,amountLabel:money(r.amount),dueLabel:money(r.balance),creditLabel:money(r.credit),paidLabel:money(r.paid),giftPending:r.gift_name&&!r.gift_delivered_at,canSettle:!r.voided_at&&(r.balance>0||r.gift_name&&!r.gift_delivered_at),canVoid:!r.voided_at&&!r.credit&&!r.paid&&!r.gift_delivered_at}));}
  get settleManaged(){return this.form?.op==="settle_reward";}
  get settlementDue(){return money(this.draft.visit_due);}
  get settlementRemaining(){return money(Math.max(0,Number(this.draft.balance)-Number(this.draft.amount||0)));}
  get rewardsDue(){return money(this.extension.reward_payable);}
  get rewardRuleChoices(){return (this.draft.reward_snapshot||[]).filter(r=>this.moduleOn(r.kind)).map(r=>choice(r.id,(r.kind==="flip"?"Lật vợt":"Khuyên")+" · "+r.name+" · "+money(r.amount)));}
  get todayFish(){return this.fishSummaryRows(this.extension.today);}
  get filteredFish(){return this.fishSummaryRows(this.invHistory?.summary||this.extension.today);}
  get periodFish(){return this.fishSummaryRows(this.business?.managed_fish);}
  fishSummaryRows(summary){return (summary?.catches||[]).map(r=>({...r,key:r.fish_type_id+"-"+r.name+"-"+r.unit+"-"+r.outcome,label:outcomeLabels[r.outcome],tone:"sm-fish-"+(r.outcome==="pending"||r.unknown?"amber":r.outcome==="void"?"gray":r.outcome==="reported"?"blue":"teal"),quantityLabel:(r.fish_count!=null&&r.unit!=="head"?r.fish_count+" cá · ":"")+unitsLabel(r.units,r.unit)}));}
  get limitedCanCatch(){return (this.extension.permissions?.includes("record_catch")||this.extension.permissions?.includes("managed_catch"))&&this.moduleOn("catch")&&!this.extension.hidden_quick?.includes("report");}
  get memberPermissions(){return ["full_read","operational_read",...(this.extension.staff_actions||[])].map(k=>field("perm_"+k,k==="full_read"?"Cho xem toàn bộ số liệu, tài chính và khách hàng (nhạy cảm)":k==="operational_read"?"Xem dữ liệu ô và bảng giá đang hoạt động":operationNames[k]||k,"checkbox"));}
  get canManageMember(){return this.settingsReady;}
  
  get pondOptions(){return this.ponds.filter(p=>String(p.id)===String(this.pondId)||((!p.archived_at||this.showArchivedPonds)&&(!p.hidden_from_picker||this.showHiddenPonds))).map(p=>({...p,name:(String(p.id)===this.defaultPond?"★ ":"")+p.name+(p.archived_at?" · Lưu trữ":"")+(p.hidden_from_picker?" · Ẩn":""),selected:String(p.id)===String(this.pondId)}));}
  get seats(){const nearby=(this.data?.calendar_bookings||[]).filter(b=>Date.parse(b.arrival_at)<=this.now+3600000&&Date.parse(b.ends_at)>this.now);const display=this.data?{...this.data,bookings:[...nearby.slice().reverse(),...(this.data.bookings||[])]}:null;const locks=this.data?.locked_seats||[];return this.profile?seatRows(display,this.now).map(r=>{const state=locks.includes(r.number)?"locked":r.state,eventLinked=this.activeEvents.some(t=>r.visit?.tournament_active&&String(t.id)===String(r.visit.tournament_id));return {...r,state,eventLinked,competitionLinked:eventLinked&&this.activeEvents.some(t=>t.competition&&String(t.id)===String(r.visit?.tournament_id)),label:state==="locked"?"Ô "+r.number+" · Đã khóa":r.label+(r.visit?.session_ca?" · "+r.visit.session_ca:""),selected:this.selected===r.number,css:"sm-seat sm-"+state+(eventLinked?" sm-event-seat":"")+(this.selected===r.number?" sm-selected":"")};}):[];}
  get current(){return this.seats.find(s=>s.number===this.selected);}
  get visit(){return this.current?.visit;}
  get booking(){return this.selectedCalendar||this.current?.booking;}
  get seatCalendarRows(){return this.calendarRows.filter(b=>b.seat===this.selected);}
  get activePlans(){return (this.data?.plans||[]).filter(p=>p.active);}
  get planChoices(){return this.activePlans.map(p=>choice(p.id,p.name+" · "+duration(p.minutes)+" · "+money(p.price)));}
  get customerChoices(){return [choice("","Khách lẻ / không nhập tên"),...(this.data?.customers||[]).filter(c=>c.active&&(matches(this.pickerQuery,c.name,c.phone)||String(c.id)===String(this.draft.customer_id))).map(c=>choice(c.id,c.name+(c.phone?" · "+c.phone:"")))];}
  get productChoices(){return activeCatalog(this.data).filter(p=>matches(this.pickerQuery,p.name)||String(p.id)===String(this.draft.product_id)).map(p=>choice(p.id,p.name+" · "+money(p.price)+"/"+p.unit));}
  get categoryChoices(){return this.data.categories.map(c=>choice(c.id,c.name+(c.active?"":" (Ngừng bán)")));}
  get catalog(){return this.data.categories.map(c=>({...c,icon:groupIcon(c),count:this.data.products.filter(p=>p.category_id===c.id).length,tone:"sm-catalog-"+groupTone(c),products:this.data.products.filter(p=>p.category_id===c.id&&matches(this.query,p.name,c.name)).map(p=>({...p,icon:productIcon(p,c),priceLabel:money(p.price)}))}));}
  get customers(){return this.data.customers.filter(c=>(this.showArchivedCustomers||c.active)&&matches(this.customerQuery,c.name,c.phone,c.tier)&&(!this.debtOnly||c.debt>0)).map(c=>({...c,avatar:c.avatar_id?this.path+"/images/"+c.avatar_id:null,hasDebt:c.debt>0,debtLabel:money(c.debt),spentLabel:money(c.spent),lastLabel:stamp(c.last_visit)}));}
  get paid(){return money(this.data?.summary.paid);}
  get unpaid(){return money(this.data?.summary.unpaid);}
  get occupied(){return this.data?.summary.occupied||0;}
  get ending(){return this.seats.filter(s=>["late","ending"].includes(s.state)).length;}
  get bookingCount(){return this.data?.booking_total||this.data?.bookings.length||0;}
  get newPondForm(){return this.form?.op==="new_pond";}
  get draftVisitMatchesCurrent(){return String(this.draft.visit_id)===String(this.visit?.id);}
  get formTitle(){return this.rewardSetup0411?(this.draft.kind==="ring"?"◇ Thiết lập khuyên":"↻ Giá lật vợt"):this.receive0411?"🎣 Nhận ô "+this.selected:this.payment0411?"▣ Thanh toán hóa đơn":this.bookingForm049?(this.form.op==="book"?"🔖 Giữ ô nhanh · Ô "+this.selected:"📅 Đặt ô theo lịch"):this.quickReward?(this.draft.kind==="flip"?"↻ Lật vợt":"◇ Thưởng khuyên"):this.fishForm?this.fishKind:this.form?operationNames[this.form.op]:"";}
  get showCheckout(){return this.form?.op==="checkout";}
  get checkoutTotal(){return money(Math.max(0,(this.visit?.subtotal||0)-(this.visit?.paid_amount||0)-(this.visit?.award_credit||0)-(this.visit?.deposit_credit||0)-(this.visit?.fish_credit||0)-(this.visit?.debt_waiver||0)-Number(this.draft.discount||0)));}
  get selectedTotal(){return money(this.visit?.subtotal);}
  get balanceLabel(){return money(this.visit?.balance);}
  get paidLabel(){return money(this.visit?.paid_amount);}
  get paymentState(){const v=this.visit;return !v?"":v.balance===0?"Đã tất toán":v.paid_amount>0||v.award_credit>0||v.deposit_credit>0||v.fish_credit>0||v.debt_waiver>0?"Đã thu / cấn một phần":"Chưa thanh toán";}
  get hasBalance(){return this.visit?.balance>0;}
  get integrationReady(){return this.data?.integration_available;}
  get eventChoices(){
    if(this.embedded)return this.receiveHere?[choice(this.embeddedEvent.id,this.embeddedEvent.title)]:[];
    return (this.data?.live_events||[]).filter(t=>Number(t.capacity)>=this.selected&&!(t.excluded_seats||[]).map(Number).includes(Number(this.selected))&&this.eventOpen(t)).map(t=>choice(t.id,t.title));
  }
  get bookingEvents(){return [choice("","Không liên kết giải"),...this.eventChoices.filter(o=>this.embedded?this.embeddedEvent?.mode==="live":this.data.live_events.some(t=>String(t.id)===o.value&&t.mode==="live"))];}
  get receiveEvents(){return [choice("","Không liên kết giải"),...this.eventChoices];}
  get policyChoices(){return [choice("base","Đã gồm trong giá ca"),choice("free","Miễn phí giải (vẫn thu ca câu)"),choice("surcharge","Thu phụ phí giải riêng")];}
  get feeChoices(){return [choice("preset","Áp dụng phí đã thiết lập của chương trình"),...this.policyChoices];}
  get receiveDefaultEvent(){if(this.embedded)return this.preselectEvent;const running=this.eventChoices.filter(x=>this.runningReceiveEvents.some(t=>String(t.id)===x.value));return running.find(x=>x.value===String(this.rankEventId))?.value||running[0]?.value||"";}
  get receiveEventOptions(){const bookingId=this.booking?.tournament_id;return this.receiveEvents.filter(o=>!bookingId||String(bookingId)===o.value).map(o=>o.value?{...o,label:"🏆 "+o.label}:{...o,label:"🎣 Câu thường"}).filter(o=>!o.value||this.runningReceiveEvents.some(t=>String(t.id)===o.value)||String(bookingId)===o.value);}
  get preselectEvent(){
    if(this.embedded)return this.receiveHere?String(this.programId):"";
    if(this.eventChoices.some(x=>x.value===this.programId))return this.programId;
    const running=this.eventChoices.filter(x=>this.data.live_events.some(t=>String(t.id)===x.value&&t.status==="running"));
    return "";
  }
  get programOptions(){
    const events=(this.data?.live_events||[]).map(t=>choice(t.id,t.title));
    if(this.programId&&!events.some(o=>o.value===this.programId))events.unshift(choice(this.programId,this.finance?.tournament?.title||"Chương trình #"+this.programId));
    return [choice("","Toàn hồ / không gắn giải"),...events];
  }
  get selectedPrograms(){return this.programOptions.map(o=>({...o,selected:o.value===this.programId}));}
  get selectedProgram(){return this.finance?.tournament;}
  @tracked financeActor="";
  get financeStaff(){return (this.finance?.staff_totals||[]).map(r=>({...r,value:String(r.actor_id??"unknown"),label:actorLabel(r),receivedLabel:money(r.received),spentLabel:money(r.spent),netLabel:money(r.net)}));}
  @action selectFinanceActor(e){this.financeActor=e.target.value;this.loadFinance();}
  get financeParams(){return {actor:this.financeActor||undefined,tournament_id:this.programId||undefined,from:this.financeFrom||undefined,to:this.financeTo||undefined};}
  get financeExport(){const p=new URLSearchParams();for(const [k,v] of Object.entries(this.financeParams))if(v)p.set(k,v);return this.path+"/finance.csv?"+p.toString();}
  get financeSummary(){const x=this.finance?.summary;if(!x)return [];return [["Thực thu",x.received],["Thực chi",x.cash_expense],["Tiền thu trừ chi",x.cash_net],["Thu từ lượt câu",x.payment_received],["Thu tài trợ/khác",x.other_income],["Giá trị thưởng/quà",x.award_value],["Cấn trừ thưởng (phi tiền)",x.credit_offset],["Hóa đơn phát sinh trong kỳ",x.period_billed],["Giá trị toàn bộ hóa đơn",x.billed],["Tiền ca",x.fishing],["Phí giải",x.event_fee],["Dịch vụ",x.service],["Bán cá trong hóa đơn",x.fish_sale],["Cọc / cấn cá / giảm nợ",x.other_credits],["Giảm giá",x.discount],["Còn phải thu hóa đơn",x.receivable],["Ô đang câu còn thu",x.active_due],["Lượt đã trả còn nợ",x.closed_due],["Nợ bổ sung khách quen",x.manual_due],["Phải thu bán cá",x.fish_receivable],["Phải trả mua/bồi cá",x.fish_payable],["Thưởng chưa trả",x.reward_payable],["Tiền cọc đang giữ",x.deposits_held]].map(([label,v])=>({label,value:money(v),tone:metricTone(label)}));}
  get financePolicy(){const p=this.finance?.settings||{};return {...p,feeLabel:this.policyChoices.find(x=>x.value===p.fee_mode)?.label||"Đã gồm trong giá ca",surchargeLabel:money(p.surcharge),budgetLabel:money(p.budget)};}
  get financeVisitRows(){return (this.finance?.visits||[]).map(v=>({...v,balanceLabel:money(v.balance),paidLabel:money(v.paid_amount),creditLabel:money(v.award_credit),totalLabel:money(v.subtotal),canPay:v.balance>0,canLinkHistory:!v.tournament_id&&v.status!=="open",tone:v.status==="open"?"sm-tone-green":v.status==="paid"?"sm-tone-gray":"sm-tone-amber",stateLabel:({open:"Đang câu",released:"Đã trả còn nợ",paid:"Đã tất toán"})[v.status],path:BASE+"?pond_id="+encodeURIComponent(this.pondId)+"&seat="+v.seat+"&program_id="+encodeURIComponent(v.tournament_id||"")}));}
  get financePayments(){return (this.finance?.payments||[]).map(r=>({...r,images:imageLinks(r,this.path),actorLabel:actorLabel(r),amountLabel:money(r.amount),time:stamp(r.paid_at),methodLabel:payments.find(p=>p.value===r.payment_method)?.label}));}
  get financeIncomes(){return (this.finance?.incomes||[]).map(r=>({...r,images:imageLinks(r,this.path),actorLabel:actorLabel(r),managed:String(r.reference||"").startsWith("sm041:"),amountLabel:money(r.amount),time:stamp(r.received_at),methodLabel:payments.find(p=>p.value===r.payment_method)?.label}));}
  get financeExpenses(){return (this.finance?.expenses||[]).map(r=>({...r,images:imageLinks(r,this.path),actorLabel:actorLabel(r),managed:String(r.reference||"").startsWith("sm041:")||String(r.reference||"").startsWith("sm043:rung:sm044:"),amountLabel:money(r.amount),cashLabel:money(r.cash_amount),creditLabel:money(r.credit_amount),time:stamp(r.spent_at),categoryLabel:expenseKinds.find(p=>p.value===r.category)?.label}));}
  get financePagePrev(){return (this.finance?.page||1)>1;}
  get financePageNext(){return this.finance&&this.finance.page*50<this.finance.summary.visits;}
  get ledgerPrev(){return (this.finance?.ledger_page||1)>1;}
  get ledgerNext(){const r=this.finance;return r&&r.ledger_page*100<(r.ledger_total??Math.max(r.summary.payment_count,r.summary.income_count,r.summary.expense_count));}
  get hasProgram(){return Boolean(this.programId);}
  get programControlPath(){return this.managerEventsPath+"&id="+encodeURIComponent(this.programId);}
  get eventFeeLabel(){return money(this.visit?.event_fee);}
  get awardCreditLabel(){return money(this.visit?.award_credit);}
  get reportIncomes(){return (this.report?.incomes||[]).map(r=>({...r,images:imageLinks(r,this.path),actorLabel:actorLabel(r),managed:String(r.reference||"").startsWith("sm041:"),amountLabel:money(r.amount),time:stamp(r.received_at)}));}
  
  get canLink(){return this.integrationReady&&(this.embedded?Boolean(this.preselectEvent):this.eventChoices.length)&&!this.visit?.tournament_id;}
  get managerEventsPath(){return BASE+"/giai-dau?pond_id="+encodeURIComponent(this.pondId);}
  get managerCreatePath(){return this.managerEventsPath+"&create=true";}
  get liveUpcomingCount(){return this.liveEvents.filter(t=>["open","closed"].includes(t.status)).length;}
  get liveRunningCount(){return this.liveEvents.filter(t=>["running","settling"].includes(t.status)).length;}
  get liveFinishedCount(){return this.liveEvents.filter(t=>t.status==="finished").length;}
  get weighPath(){return this.managerEventsPath+"&id="+this.visit?.tournament_id+"&seat="+this.selected;}
  get debts(){return (this.data?.debts||[]).map(v=>({...v,balanceLabel:money(v.balance),time:stamp(v.closed_at)}));}

  get fee(){return money(this.visit?.fee);}
  get service(){return money(this.visit?.service);}
  get selectedTime(){return this.visit?stamp(this.visit.started_at)+" – "+stamp(this.visit.ends_at):"";}
  get bookingTime(){return stamp(this.booking?.arrival_at);}
  get visibleLines(){return (this.visit?.lines||[]).map(l=>({...l,total:money(l.unit_price*l.quantity),unitLabel:money(l.unit_price),canVoid:l.kind==="service"&&!l.voided_at}));}
  get visibleCatches(){return (this.visit?.catches||[]).map(r=>({...r,label:r.quantity+" cá"+(r.grams?" · "+(r.grams/1000).toLocaleString("vi-VN")+" kg":" · chưa cân")}));}
  get orderReady(){return activeCatalog(this.data).length>0;}
  get showPicker(){return ["book","book_calendar","add_service"].includes(this.form?.op)&&!(this.form?.op==="receive"&&this.booking);}
  get productPicker(){return this.form?.op==="add_service";}
  get receiveReady(){return this.activePlans.length>0;}
  get bookReady(){return !this.current?.visit&&!this.booking&&!(this.data?.locked_seats||[]).includes(this.selected);}
  get moveChoices(){return this.seats.filter(s=>s.state==="free").map(s=>choice(s.number,"Ô "+s.number));}
  get activeEvents(){return this.liveEvents.filter(t=>["running","settling"].includes(t.status));}
  @action filterLive(key,e){this[key]=e.target.value;this.livePage=1;}
  @action pageLive(delta){this.livePage=Math.max(1,Math.min(this.livePageCount,this.livePage+delta));}
  get filteredLive(){const rows=this.liveEvents.filter(t=>matches(this.liveQuery,t.title)&&(!this.liveStatus||this.liveStatus===t.status));return [...rows].sort((a,b)=>this.liveSort==="old"?Date.parse(a.starts_at)-Date.parse(b.starts_at):Date.parse(b.starts_at)-Date.parse(a.starts_at));}
  get livePageCount(){return Math.max(1,Math.ceil(this.filteredLive.length/10));}
  get liveVisible(){return this.filteredLive.slice((this.livePage-1)*10,this.livePage*10);}
  get livePrev(){return this.livePage>1;}
  get liveNext(){return this.livePage<this.livePageCount;}
  @tracked liveTrash=null;
  @tracked liveTrashPond="";
  get showLiveTrash(){return this.liveTrashPond===this.pondId&&this.liveTrash!==null;}
  @action async loadLiveTrash(page=1){
    if(this.locked||!this.isOwner)return;
    const pond=this.pondId;this.busy=true;this.error="";
    try{const r=await ajax("/giai-dau/list.json",{data:{manager_pond_id:pond,trash:"true",page:typeof page==="number"?page:1}});if(this.pondId===pond){this.liveTrash=r;this.liveTrashPond=pond;}}catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action closeLiveTrash(){this.liveTrash=null;this.liveTrashPond="";}
  @action async deleteLive(t){
    if(this.locked||!this.isOwner||!window.confirm("Chuyển giải “"+t.title+"” vào thùng rác? Có thể khôi phục trong 15 ngày. Sau đó tự xóa vĩnh viễn. Dữ liệu thu chi được giữ lại."))return;
    const pond=this.pondId;this.busy=true;
    try{await ajax("/giai-dau/"+t.id+".json",{type:"DELETE",data:{confirm:"true",manager_pond_id:pond}});if(this.pondId===pond){this.update(await ajax(this.path+".json"));this.notice="Đã chuyển giải vào thùng rác 15 ngày.";this.liveTrash=null;}}catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action async restoreLive(t){
    if(this.locked||!this.isOwner||!window.confirm("Khôi phục giải “"+t.title+"”?"))return;
    const pond=this.pondId;this.busy=true;this.error="";
    try{await ajax("/giai-dau/"+t.id+"/restore.json",{type:"POST",data:{manager_pond_id:pond}});if(this.pondId===pond){this.update(await ajax(this.path+".json"));this.liveTrash=await ajax("/giai-dau/list.json",{data:{manager_pond_id:pond,trash:"true",page:1}});this.liveTrashPond=pond;this.notice="Đã khôi phục giải đấu.";}}catch(e){this.setError(e);}finally{this.busy=false;}
  }
  get trashPrevious(){return Math.max(1,(this.liveTrash?.page||1)-1);}
  get trashNext(){return (this.liveTrash?.page||1)+1;}
  @action async copyLive(t){try{await navigator.clipboard.writeText(new URL("/giai-dau/"+encodeURIComponent(t.public_slug),window.location.origin).href);this.notice="Đã sao chép đường dẫn giải.";}catch(e){this.setError(e);}}
  get liveEvents(){return (this.data?.live_events||[]).map(t=>({...t,path:this.integrationReady?this.managerEventsPath+"&id="+t.id:"/giai-dau/"+encodeURIComponent(t.public_slug)+"?manage=true",financePath:BASE+"?pond_id="+encodeURIComponent(this.pondId)+"&tab=finance&program_id="+t.id,time:stamp(t.actual_started_at||t.starts_at),startLabel:t.actual_started_at?"Đã bắt đầu":"Bắt đầu dự kiến",endTime:stamp(t.stopped_at||t.ends_at),endLabel:t.stopped_at?"Đã kết thúc":"Kết thúc dự kiến",occupiedProgress:Math.max(0,Math.min(Number(t.capacity)||1,Number(t.booked_count)||0)),pondName:this.data?.pond?.name,logoUrl:this.data?.pond?.logo_url,stateLabel:({open:"Đang nhận đặt ô",closed:"Đã chốt",running:"Đang thi đấu",settling:"Chờ tổng kết",finished:"Đã kết thúc",cancelled:"Đã hủy"})[t.status]}));}
  get csvPath(){return this.path+"/report.csv?day="+encodeURIComponent(this.report?.summary.date||this.day);}
  get historyRows(){return (this.history?.visits||[]).map(v=>({...v,time:stamp(v.started_at),amountLabel:money(v.paid_amount),statusLabel:({open:"Đang câu",paid:"Đã thu",released:"Trả ô còn nợ",cancelled:"Đã hủy"})[v.status]}));}
  get historyPrev(){return (this.history?.page||1)>1;}
  get historyNext(){return this.history&&this.history.page*50<this.history.total;}
  get reportSummary(){
    if(!this.report)return [];
    const s=this.report.summary;
    return [["Thực thu",s.paid],["Thu từ lượt",s.visit_paid],["Thu khác",s.other_income],["Tiền ca lượt đóng",s.fee],["Phí giải lượt đóng",s.event_fee],["Dịch vụ lượt đóng",s.service],["Cá bán trong hóa đơn",s.fish_sale],["Cọc đã ghi",s.deposit_credit],["Cấn tiền cá",s.fish_credit],["Điều chỉnh nợ",s.debt_waiver],["Cấn trừ thưởng",s.award_credit],["Giảm giá lượt đóng",s.discount],["Tiền mặt",s.cash],["Chuyển khoản",s.transfer],["Khác",s.other],["Thực chi",s.expenses],["Thu trừ chi đã ghi",s.paid-s.expenses]].map(([label,v])=>({label,value:money(v),tone:metricTone(label)}));
  }
  get receipts(){return (this.report?.receipts||[]).map(v=>({...v,opened:this.receiptId===v.id,hasDebt:v.status==="released"&&v.balance>0,paidLabel:money(v.paid_amount),subtotalLabel:money(v.subtotal),discountLabel:money(v.discount),time:stamp(v.closed_at),cancelled:v.status==="cancelled",statusLabel:({paid:"Đã thu đủ",released:"Còn nợ",cancelled:"Đã hủy"})[v.status],methodLabel:payments.find(p=>p.value===v.payment_method)?.label||"—",creditLabel:money(v.award_credit),additionalCreditLabel:money((v.deposit_credit||0)+(v.fish_credit||0)+(v.debt_waiver||0)),lineRows:v.lines.map(l=>({...l,total:money(l.unit_price*l.quantity)}))}));}
  get paymentRows(){return (this.report?.payments||[]).map(r=>({...r,images:imageLinks(r,this.path),actorLabel:actorLabel(r),amountLabel:money(r.amount),time:stamp(r.paid_at),methodLabel:payments.find(p=>p.value===r.payment_method)?.label}));}
  get expenses(){return (this.report?.expenses||[]).map(r=>({...r,images:imageLinks(r,this.path),actorLabel:actorLabel(r),managed:String(r.reference||"").startsWith("sm041:")||String(r.reference||"").startsWith("sm043:rung:sm044:"),amountLabel:money(r.amount),cashLabel:money(r.cash_amount),creditLabel:money(r.credit_amount),time:stamp(r.spent_at)}));}
  get audit(){return (this.report?.audit||[]).map(r=>auditView(r,this.path));}
  get receiptPrev(){return (this.report?.page||1)>1;}
  get receiptNext(){return this.report&&this.report.page*50<this.report.total;}
  get expensePrev(){return (this.report?.expense_page||1)>1;}
  get expenseNext(){return this.report&&this.report.expense_page*50<this.report.expense_total;}
  get auditPrev(){return (this.report?.audit_page||1)>1;}
  get auditNext(){return this.report&&this.report.audit_page*50<this.report.audit_total;}
  get rewardCanDefer(){return !this.embedded&&!this.visit?.tournament_id;}
  get rewardForm(){return this.form?.op==="grant_visit_reward";}
  get rewardGift(){return this.draft.kind==="gift";}
  get rewardOffset(){return this.draft.mode==="offset";}
  get rewardAmount(){return Math.max(0,Number(this.draft.amount)||0);}
  get rewardDue(){return Math.max(0,Number(this.visit?.balance)||0);}
  get rewardCredit(){return this.rewardOffset?Math.min(this.rewardAmount,this.rewardDue):0;}
  get rewardCash(){return this.rewardAmount-this.rewardCredit;}
  get rewardCreditLabel(){return money(this.rewardCredit);}
  get rewardCashLabel(){return money(this.rewardCash);}
  get rewardCashTitle(){return this.rewardOffset||this.draft.mode==="later"?"Hồ phải trả khách":"Tiền thưởng trả cần thủ";}
  get rewardDeferred(){return this.draft.mode==="later"||this.rewardOffset&&this.draft.payout_method==="later";}
  get rewardRemainingLabel(){return money(this.rewardDue-this.rewardCredit);}
  get rewardNeedsPayout(){return this.rewardOffset&&this.rewardCash>0;}
  get rewardInvalid(){return this.rewardGift?!String(this.draft.gift_name||"").trim():!/^\d{1,10}$/.test(String(this.draft.amount))||!Number.isSafeInteger(this.rewardAmount)||this.rewardAmount<1||this.rewardAmount>1000000000||!this.draft.confirmed;}
  get rewardQuick(){return [20000,50000,100000,200000,500000,1000000].map(value=>({value,label:money(value)}));}
  @action setRewardAmount(value){if(!this.locked)this.draft={...this.draft,amount:String(value),confirmed:false};}
  get fields(){
    if(!this.form)return [];
    const f=this.form;
    let rows=[];
    const name=(label="Tên")=>field("name",label,"text",null,{required:true,max:120});
    const note=(label="Ghi chú", max=500)=>field("note",label,"textarea",null,{max});
    const number=(key,label,min,max)=>field(key,label,"number",null,{required:true,min,max});
    const select=(key,label,options)=>field(key,label,"select",options,{required:!["customer_id","tournament_id","group_id"].includes(key)});
    const kg=(key,label,required=false)=>field(key,label,"number",null,{required,min:0,max:1000000,step:0.001});
    const amountUnit=(key,label,required=true)=>this.headUnit?field(key,label+" (con)","number",null,{required,min:0,max:1000000000}):kg(key,label+" (kg)",required);
    const active=field("active","Đang hoạt động","checkbox");
    const reason=field("reason","Lý do","text",null,{required:true,max:250});
    const timeOpts=n=>Array.from({length:n},(_,i)=>choice(String(i).padStart(2,"0"),String(i).padStart(2,"0")));
    const startFields=[field("start_day","Ngày nhận ô","date",null,{required:true}),select("start_hour","Giờ nhận (24h)",timeOpts(24)),select("start_minute","Phút",timeOpts(60))];
    const endFields=[field("end_day","Ngày hết ca","date",null,{required:true}),select("end_hour","Giờ hết (24h)",timeOpts(24)),select("end_minute","Phút",timeOpts(60))];
    switch(f.op){
      case "save_member":rows=[field("username","Username Discourse","text",null,{required:true,max:100}),select("level","Mẫu quyền",this.levelChoices),...this.memberPermissions];break;
      case "save_fish_catalog":rows=[field("name","Tên loại cá","text",null,{required:true,max:80}),select("catalog_group","Nhóm cá",this.fishGroupChoices),select("unit","Đơn vị quản lý",[choice("head","Số con"),choice("gram","Khối lượng kg")]),active];break;
      case "save_fish_group":
      case "save_plan_group":rows=[field("name",this.form.op==="save_fish_group"?"Tên nhóm cá":"Tên nhóm ca","text",null,{required:true,max:80}),select("color","Màu nhóm",planColors.map(c=>choice(c,({blue:"Xanh dương",green:"Xanh lá",amber:"Vàng",purple:"Tím",teal:"Xanh ngọc",gray:"Xám"})[c])))];break;
      case "inventory_type":rows=[select("fish_type_id","Loại cá",this.inventoryAllChoices),select("unit","Đơn vị quản lý",[choice("head","Trắm đen · số con"),choice("gram","Các loại khác · kg")]),this.draft.unit==="head"?number("low_stock","Ngưỡng báo tồn thấp (con)",0,1000000000):kg("low_stock","Ngưỡng báo tồn thấp (kg)",true)];break;
      case "inventory_reconcile":rows=[amountUnit("lake","Tồn hồ"),amountUnit("trang","Tồn tráng"),reason];break;
      case "inventory_stock":rows=[select("fish_type_id","Loại cá",this.inventoryChoices),select("kind","Hình thức",[choice("external","Bồi cá từ bên ngoài"),choice("transfer","Bồi từ tráng (không ghi chi lần nữa)"),choice("loss","Hao hụt hồ")]),amountUnit("units",this.headUnit?"Số lượng":"Khối lượng"),...(this.headUnit?[kg("grams","Trọng lượng kg (tùy chọn)")]:[]),field("occurred_at","Ngày giờ thực tế (VN)","datetime-local"),...(this.draft.kind==="external"?[field("party","Nhà cung cấp (tùy chọn)","text",null,{max:120}),number("total","Tổng chi phí bồi (đ)",0,1000000000),select("settle","Thanh toán",[choice("later","Chưa thanh toán"),...payments.filter(r=>r.value!=="other")]),field("confirmed","Xác nhận thực chi nếu đã thanh toán","checkbox")]:[]),note()];break;
      case "managed_catch":rows=[select("fish_type_id","Loại cá",this.inventoryChoices),number("quantity","Số cá",1,1000),kg("grams","Khối lượng kg (không bắt buộc khi báo cá)"),select("outcome","Xử lý cá",[choice("pending","Chờ xử lý"),choice("release","Thả lại hồ"),choice("keep","Cần thủ mang về"),...(this.showFlip?[choice("flip","Lật vợt, thả lại hồ")]:[])]),field("occurred_at","Giờ lên cá (VN)","datetime-local"),note()];break;
      case "resolve_fish":rows=[select("outcome","Xử lý",[choice("release","Thả lại hồ"),choice("keep","Cần thủ mang về"),...(this.showFlip?[choice("flip","Lật vợt, thả lại hồ")]:[])]),kg("grams","Bổ sung kg nếu cần"),field("occurred_at","Giờ xử lý / lật vợt thực tế (VN)","datetime-local"),note()];break;
      case "void_managed_catch":case "void_reward":rows=[reason];break;
      case "ring_stock":rows=[select("action","Thao tác khuyên",[choice("add_lake","Bổ sung trực tiếp vào hồ"),choice("add_store","Nhập kho"),choice("attach","Từ kho gắn lên cá"),choice("remove","Thu từ hồ về kho"),choice("lose_lake","Mất / mang đi từ hồ"),choice("lose_store","Hao hụt trong kho")]),number("quantity","Số khuyên",1,1000000),field("note","Lý do / ghi chú","text",null,{required:true,max:500})];break;
      case "save_reward_rule":rows=[select("kind","Loại thưởng",[...(this.showFlip?[choice("flip","Lật vợt")]:[]),...(this.showRing?[choice("ring","Khuyên")]:[])]),name("Tên bảng giá / loại khuyên"),...(this.draft.kind==="flip"?[select("price_unit","Đơn vị giá",[choice("head","Theo con"),choice("kg","Theo kg")])]:[]),{...select("fish_type_id","Loại cá",[choice("","Mọi loại (chỉ với khuyên)"),...this.inventoryAllChoices]),required:false},number("amount","Tiền thưởng (đ; 0 nếu chỉ hiện vật)",0,1000000000),field("gift_name","Tên hiện vật (nếu có)","text",null,{max:250}),...(this.draft.kind==="ring"?[field("track_stock","Theo dõi số khuyên trong hồ / kho","checkbox"),...(!this.draft.fish_type_id?this.fishGroupRows.map(g=>field("ring_group_"+g.id,"🐟 "+g.name,"checkbox")):[])]:[]),field("starts_at","Từ ngày giờ (VN; trống = mặc định)","datetime-local"),field("ends_at","Đến ngày giờ (VN; tùy chọn)","datetime-local"),field("weekdays","Ngày lặp (0=CN, 1=T2, … 6=T7; VD 5,6)","text",null,{max:20}),field("start_clock","Giờ bắt đầu trong ngày (HH:mm)","time"),field("end_clock","Giờ kết thúc trong ngày (HH:mm)","time"),number("priority","Ưu tiên (số lớn hơn được chọn trước)",0,10000),field("stock_day","Chỉ ngày bồi loại cá này","checkbox"),...(this.draft.kind==="ring"?[field("limit_count","Giới hạn số lượt (trống = không giới hạn)","number",null,{min:1,max:1000000}),field("unique_code","Yêu cầu mã khuyên riêng, không sử dụng lại","checkbox")]:[]),active];break;
      case "quick_reward":rows=[select("fish_type_id","Loại cá",this.inventoryAllChoices),{...select("catch_id","Cá nhận thưởng",this.rewardCatchChoices),required:false},...(!this.draft.catch_id?[number("quantity","Số cá",1,1000)]:[]),kg("grams","Trọng lượng nếu cần"),field("occurred_at","Giờ ghi nhận (VN)","datetime-local"),select("reward_rule_id","Bảng giá / khuyên",this.quickRewardChoices),...(this.draft.kind==="ring"?[number("reward_quantity","Số khuyên",1,1000),field("code","Mã khuyên (tùy chọn)","text",null,{max:100}),...(this.selectedClaimRule?.track_stock?[select("ring_outcome","Khuyên sau khi trao",this.ringOutcomeChoices)]:[])]:[]),...(this.isOwner?[field("override_price","Tổng tiền tùy chỉnh (trống = bảng giá)","number",null,{min:0,max:1000000000}),{...field("price_reason","Lý do đổi giá"),required:this.draft.override_price!==""}]:[]),select("method","Thanh toán",[choice("later","Chưa trao / trả"),choice("offset","Cấn hóa đơn, dư ghi phải trả"),...payments.filter(x=>x.value!=="other")]),...(this.quickRewardRule?.gift_name?[field("deliver","Đã trao hiện vật","checkbox")]:[]),field("confirmed","Xác nhận khoản đã trả / cấn thực tế","checkbox"),note()];break;
      case "claim_reward":rows=[select("reward_rule_id","Bảng thưởng / khuyên",[choice("","— Chọn —"),...this.rewardRuleChoices]),number("quantity","Số khuyên (lật vợt tự tính theo số cá)",1,1000),field("code","Mã khuyên (nếu có)","text",null,{max:100}),field("proof","Ảnh / mã minh chứng (tùy chọn)","text",null,{max:500}),...(this.selectedClaimRule?.track_stock?[select("ring_outcome","Khuyên sau khi trao",this.ringOutcomeChoices)]:[])];break;
      case "settle_reward":rows=[number("amount","Số tiền thực trả/cấn (đ)",0,this.draft.balance),select("method","Hình thức",[choice("offset","Cấn vào số còn phải thu"),choice("cash","Tiền mặt"),choice("transfer","Chuyển khoản")]),...(this.draft.giftPending?[field("deliver","Đã trao hiện vật","checkbox")]:[]),field("confirmed","Xác nhận khoản tiền / quà thực tế đã trao hoặc cấn","checkbox")];break;
      case "rename_pond":rows=[field("name","Tên hồ","text",null,{required:true,max:140}),field("address","Địa chỉ","text",null,{required:true,max:250})];break;
      case "archive_pond":rows=[field("confirm_archive","Xác nhận hồ và toàn bộ dữ liệu sẽ bị xóa vĩnh viễn sau 15 ngày nếu không khôi phục","checkbox")];break;
      case "restore_pond":rows=[];break;
      case "book_calendar":rows=[select("seat","Ô đặt",this.allSeatChoices),...(this.integrationReady&&!this.embedded?[select("tournament_id","Đặt cho giải (tùy chọn)",this.bookingEvents)]:[]),select("customer_id","Khách quen",this.customerChoices),field("guest_name","Tên khách lẻ (tùy chọn)","text",null,{max:120}),field("guest_phone","SĐT (riêng tư)","tel",null,{max:40}),select("plan_id","Ca câu & giá",this.planChoices),field("arrival_at","Giờ đến (VN)","datetime-local",null,{required:true}),field("ends_at","Hết giờ (trống = tự tính theo ca)","datetime-local"),field("deposit_amount","Tiền cọc đã thu (đ)","number",null,{min:0,max:100000000}),select("payment_method","Hình thức thu cọc",payments),note()];break;
      case "cancel_booking":rows=[reason,...(this.booking?.deposit_amount?[field("refund_deposit","Xác nhận đã hoàn toàn bộ tiền cọc","checkbox")]:[])];break;
      case "batch_release":rows=[field("confirm_release","Đã kiểm tra khách thực sự ra về","checkbox"),{...field("confirm_unpaid","Chấp nhận giữ công nợ chưa thu","checkbox"),hidden:!this.bulkUnpaidCount}];break;
      case "batch_pay":rows=[{...select("payer_visit_id","Người thanh toán (không bắt buộc)",this.payerChoices),required:false},select("payment_method","Hình thức",payments),note("Ghi chú thanh toán")];break;
      case "release_unpaid":rows=[field("confirm_unpaid","Xác nhận khách đã ra về, giữ lại công nợ","checkbox")];break;
      case "close_day":rows=[field("day","Ngày chốt sổ","date",null,{required:true}),field("opening_cash","Tiền mặt đầu ngày (đ)","number",null,{min:0}),field("actual_cash","Tiền mặt kiểm đếm (đ)","number",null,{min:0}),field("cash_reason","Lý do chênh lệch","text",null,{max:500}),field("confirmed","Xác nhận lưu ảnh chụp số liệu, không xóa lịch sử","checkbox")];break;
      case "customer_debt_pay":rows=[number("amount","Số tiền thực thu (đ)",1,1000000000),select("payment_method","Hình thức",payments),note()];break;
      case "customer_debt_adjust":rows=[number("target","Số dư nợ mới (đ)",0,200000000000000),reason];break;
      case "save_fish_type":rows=[field("name","Loại cá","text",null,{required:true,max:80}),number("buy_price","Thu mua (đ/kg)",0,100000000),number("wholesale_price","Bán thị trường (đ/kg)",0,100000000),number("retail_price","Bán lẻ (đ/kg)",0,100000000),field("buy_active","Đang thu mua","checkbox")];break;
      case "fish_document":rows=[select("mode","Nghiệp vụ",this.fishModeChoices),...((this.draft.kind==="buy"||this.draft.kind==="sell"&&this.draft.mode==="retail")?[{...select("visit_id","Lượt đang câu (tùy chọn)",[choice("","Khách ngoài hồ"),...(this.data?.visits||[]).map(v=>choice(v.id,"Ô "+v.seat+" · "+(v.guest_name||"Khách lẻ")))]),required:false}]:[]),...(this.draft.visit_id?[]:[field("party","Nhà cung cấp / người mua","text",null,{max:120})]),...(this.draft.kind==="stock"?[field("extra","Chi phí vận chuyển / khác (đ)","number",null,{min:0,max:1000000000})]:[]),...(this.draft.kind==="sell"?[field("final_total","Tổng thỏa thuận (đ; trống = tổng theo kg)","number",null,{min:0,max:1000000000})]:[]),field("reason","Lý do điều chỉnh giá / tồn","text",null,{max:250,required:this.draft.kind==="adjust"}),select("settle","Thanh toán",this.fishPayChoices),{...field("paid","Thực thu/chi (đ; trống = toàn bộ)","number",null,{min:0,max:1000000000}),hidden:!["cash","transfer","other"].includes(this.draft.settle)},field("attachment_ref","Mã chứng từ / tham chiếu ảnh","text",null,{max:500}),note("Ghi chú",1000)];break;
      case "fish_settlement":rows=[number("amount","Số tiền thanh toán (đ)",1,1000000000),select("payment_method","Hình thức",this.draft.canOffset?[...payments,choice("offset","Cấn vào hóa đơn ô")]:payments)];break;
      case "new_pond":rows=[field("name","Tên hồ câu","text",null,{required:true,max:140}),field("address","Địa chỉ","text",null,{required:true,max:250}),number("seat_count","Tổng số ô câu",1,500),number("warning_minutes","Nhắc trước hết ca (phút)",1,180)];break;
      case "configure":rows=[field("name","Tên hồ câu","text",null,{required:true,max:140}),field("address","Địa chỉ","text",null,{required:true,max:250}),number("seat_count","Số ô",1,500),number("warning_minutes","Nhắc trước khi hết ca (phút)",1,180)];break;
      case "save_category":rows=[field("name","Tên nhóm dịch vụ","text",null,{required:true,max:80}),active];break;
      case "save_product":rows=[select("category_id","Danh mục",this.categoryChoices),name("Tên sản phẩm / dịch vụ"),field("unit","Đơn vị (lon, suất, gói...)","text",null,{required:true,max:40}),number("price","Giá bán (đ)",0,100000000),active];break;
      case "save_plan":rows=[field("name","Tên ca / gói nối ca","text",null,{required:true,max:100}),number("minutes","Thời lượng (phút)",1,1440),number("price","Giá (đ)",0,100000000),select("group_id","Nhóm ca",this.planGroupChoices),active];break;
      case "save_customer":rows=[name("Tên khách"),field("phone","Số điện thoại","tel",null,{max:40}),field("tier","Nhóm khách / hạng thành viên","text",null,{max:60}),note("Ghi chú",1000),active,field("remove_avatar","Bỏ ảnh đại diện","checkbox")];break;
      case "book":rows=[...(this.data?.full_integration_available?[select("tournament_id","Đặt ô cho chương trình",this.bookingEvents)]:[]),select("customer_id","Khách quen",this.customerChoices),field("guest_name","Tên khách (nếu không chọn khách quen)","text",null,{max:120}),field("arrival_at","Giờ dự kiến đến (giờ VN)","datetime-local",null,{required:true}),note()];break;
      case "receive":rows=[select("plan_id","Chọn ca câu",this.planChoices),...startFields,...endFields.map(r=>({...r,hidden:!this.manualEnd})),...(this.integrationReady&&!this.embedded?[select("tournament_id","Giải đấu / sự kiện",this.receiveEventOptions)]:[]),{...field("paid_now","Khách đã thanh toán toàn bộ","checkbox"),hidden:this.limitedStaff&&!this.cashStaff},{...select("payment_method","Hình thức thu",payments),hidden:!this.draft.paid_now},{...note(),hidden:!this.advanced}];break;
      case "move_booking":rows=[select("seat","Ô đặt mới",this.booking?.ends_at?this.allSeatChoices:this.moveChoices)];break;
      case "edit_session":rows=[...startFields,...endFields,reason];break;
      case "edit_guest":rows=[];break;
      case "add_services":rows=[];break;
      case "grant_visit_reward":rows=[select("kind","Loại quà",[choice("cash","Rung tiền"),choice("gift","Quà hiện vật")]),...(this.rewardGift?[field("gift_name","Tên quà hiện vật","text",null,{required:true,max:250})]:[number("amount","Tiền Rung (đ)",1,1000000000),select("mode","Cách trao",this.rewardCanDefer?[...rewardMethods,choice("later","Ghi nhận thưởng, trả sau")]:rewardMethods),{...select("payout_method","Cách trả phần tiền còn lại",[...(this.rewardCanDefer?[choice("later","Còn phải trả khách")]:[]),...payments.filter(p=>p.value!=="other")]),hidden:!this.rewardNeedsPayout},note("Lý do (tùy chọn)")])];break;
      case "extend":rows=[select("plan_id","Chọn gói nối ca",this.planChoices)];break;
      case "add_service":rows=[select("product_id","Sản phẩm",this.productChoices),number("quantity","Số lượng",1,1000)];break;
      case "move":rows=[select("seat","Ô mới",this.moveChoices)];break;
      case "edit_catch":rows=[number("seat","Ô câu",1,this.profile.seat_count),{...select("fish_type_id","Loại cá",this.editCatchChoices),required:false},field("species","Loại khác (tùy chọn)","text",null,{max:80,hidden:!!this.draft.fish_type_id}),number("quantity","Số cá",1,1000),kg("grams","Trọng lượng (kg, tùy chọn)"),field("occurred_at","Giờ lên cá (VN)","datetime-local",null,{required:true}),note(),reason];break;
      case "record_catch":rows=[field("occurred_at","Giờ lên cá (VN)","datetime-local",null,{required:true}),{...select("fish_type_id","Loại cá (tùy chọn)",this.catalogChoices),required:false},number("quantity","Số cá",1,1000),kg("grams","Trọng lượng (kg, tùy chọn)"),...(!this.draft.fish_type_id?[field("species","Tên loại cá khác (tùy chọn)","text",null,{max:80})]:[]),...(this.catchIsManaged?[select("outcome","Xử lý cá",[choice("pending","Chờ xử lý"),choice("release","Thả lại hồ"),choice("keep","Mang về"),...(this.showFlip?[choice("flip","Lật vợt")]:[])])]:[]),note()];break;
      case "pay":rows=[number("amount","Số tiền thực thu (đ)",1,200000000000000),select("payment_method","Hình thức",payments),note("Ghi chú thanh toán")];break;
      case "release":rows=[field("confirm_unpaid","Xác nhận trả ô kể cả còn nợ","checkbox")];break;
      case "link_tournament":rows=[select("tournament_id","Chương trình",this.embedded?this.eventChoices.filter(o=>o.value===this.programId):this.eventChoices)];break;
      case "checkout":rows=[number("discount","Giảm giá (đ)",0,this.visit?.balance||0),select("payment_method","Hình thức",payments),note("Ghi chú thanh toán")];break;
      case "save_program_finance":rows=[select("fee_mode","Cách tính phí giải",this.policyChoices),field("surcharge","Phụ phí mỗi lượt (đ)","number",null,{min:1,max:100000000}),number("budget","Ngân sách dự kiến (đ)",0,100000000000)];break;
      case "link_history":rows=[number("visit_id","Mã lượt đã trả ô",1,9000000000000000),select("tournament_id","Chương trình cần đối soát",this.programOptions),field("confirm_history","Tôi xác nhận lượt này thực sự tham gia chương trình","checkbox")];break;
      case "add_expense":rows=[select("tournament_id","Chương trình (nếu có)",this.programOptions),select("category","Loại chi",expenseKinds),name("Nội dung chi"),number("amount","Tổng giá trị khoản chi (đ)",1,1000000000),field("credit_amount","Trong đó cấn trừ vào hóa đơn (đ)","number",null,{min:0,max:1000000000}),field("visit_id","Mã lượt nhận thưởng (nếu có/cấn trừ)","number",null,{min:1,max:9000000000000000}),field("reference","Mã đối soát duy nhất (bắt buộc với thưởng/Rung/quà)","text",null,{max:120}),select("payment_method","Hình thức chi tiền phần còn lại",payments),note()];break;
      case "add_income":rows=[select("tournament_id","Chương trình (nếu có)",this.programOptions),select("category","Loại thu",incomeKinds),name("Nội dung thu"),number("amount","Số tiền thực nhận (đ)",1,1000000000),field("reference","Mã đối soát (nếu có)","text",null,{max:120}),select("payment_method","Hình thức thu",payments),note()];break;
      default:rows=[reason];
    }
    if(this.quickReward){rows=rows.map(r=>({...r,label:({fish_type_id:"🐟 Loại cá",catch_id:this.visit?.tournament_active?"↳ Cá đã báo trong giải":"↳ Cá đã báo (hoặc báo mới)",reward_rule_id:"↻ Bảng giá áp dụng",method:"💳 Cách trả thưởng",override_price:"💰 Tổng tùy chỉnh (đ)",price_reason:"Lý do đổi giá",grams:"⚖ Trọng lượng (kg, nếu cần)"})[r.name]||r.label,hidden:(["override_price","price_reason","note"].includes(r.name)&&!this.advanced&&!this.draft.override_price)||(r.name==="confirmed"&&this.draft.method==="later"&&!this.draft.deliver)}));}
    if(this.quickReward&&this.visit?.tournament_active){rows=rows.filter(r=>!["grams","quantity"].includes(r.name)).map(r=>r.name==="catch_id"?{...r,required:true}:r);}
    if(this.bookingForm049){
      rows=rows.flatMap(r=>r.name==="arrival_at"?[field("arrival_day","📅 Ngày khách đến","date",null,{required:true}),field("arrival_clock","🕒 Giờ đến (24h)","text",null,{required:true,max:5})]:r.name==="ends_at"?[field("manual_booking_end","Tự nhập giờ kết thúc","checkbox"),...(this.draft.manual_booking_end?[field("booking_end_day","Ngày kết thúc","date",null,{required:true}),field("booking_end_clock","Giờ kết thúc (24h)","text",null,{required:true,max:5})]:[])]:[r]).map(r=>({...r,label:({seat:"📍 Ô đặt",plan_id:"🎣 Ca câu & giá",deposit_amount:"💰 Tiền cọc đã thu (đ)",customer_id:"👤 Khách quen",guest_name:"👤 Tên khách",guest_phone:"☎ SĐT (riêng tư)",tournament_id:"🏆 Chương trình (tùy chọn)",payment_method:"💳 Hình thức thu cọc",note:"📝 Ghi chú (tùy chọn)"})[r.name]||r.label,hidden:r.name==="payment_method"&&!Number(this.draft.deposit_amount)}));
    }
    if(this.expenseForm049){const prize=["award","rung","gift"].includes(this.draft.category);
      rows=rows.map(r=>({...r,hidden:(["credit_amount","visit_id"].includes(r.name)&&!prize)||(r.name==="reference"&&!this.draft.tournament_id&&!prize),label:({category:"🏷 "+r.label,name:"📝 "+r.label,amount:"💰 "+r.label,payment_method:"💳 "+r.label,tournament_id:"🏆 "+r.label})[r.name]||r.label}));}
    if(this.compact0410){
      const op=f.op, q=this.quickReward, ring=this.ringQuick0410;
      if(this.isClockEdit){
        rows=rows.filter(r=>!["start_day","start_hour","start_minute","end_day","end_hour","end_minute"].includes(r.name));
      }
      if(q){
        const order=this.visit?.tournament_active?["catch_id","fish_type_id","reward_rule_id","method","reward_quantity","ring_outcome","code","override_price","price_reason","note","deliver","confirmed"]:ring?["fish_type_id","reward_rule_id","reward_quantity","ring_outcome","catch_id","method","quantity","grams","code","override_price","price_reason","note","deliver","confirmed"]:["fish_type_id","reward_rule_id","quantity","grams","catch_id","method","override_price","price_reason","note","deliver","confirmed"];
        rows=rows.sort((a,b)=>(order.includes(a.name)?order.indexOf(a.name):99)-(order.includes(b.name)?order.indexOf(b.name):99));
      }
      rows=rows.map(r=>{
        const optional=(q&&ring&&["quantity","grams","code"].includes(r.name)&&!(r.name==="grams"&&this.quickRewardRule?.schedule?.price_unit==="kg"))||
          (!q&&this.timedCatch&&["species","note"].includes(r.name))||(this.rewardForm&&r.name==="note");
        const pair=q?["fish_type_id","reward_rule_id","quantity","grams","catch_id","method","reward_quantity","ring_outcome"].includes(r.name):this.timedCatch?["quantity","grams"].includes(r.name):false;
        const shortLabel=({fish_type_id:"🐟 Loại cá",catch_id:"↳ Cá nhận thưởng",reward_rule_id:ring?"◇ Chọn khuyên":"↻ Giá lật vợt",method:"💳 Cách trả thưởng",grams:"Trọng lượng (kg)",ring_outcome:"Xử lý khuyên"})[r.name];
        return {...r,label:(q||this.timedCatch)&&shortLabel?shortLabel:r.label,hidden:!!r.hidden||(optional&&!this.advanced&&!(r.name==="species"&&this.draft.species)&&!(r.name==="note"&&this.draft.note)),
          compactClass:pair?"sm0410-half":"sm0410-wide",stepper:["quantity","reward_quantity"].includes(r.name)&&this.timedCatch,
          rewardPresets:this.rewardForm&&r.name==="amount"};
      });
    }
    if(this.receive0411){
      rows=rows.flatMap(r=>r.name==="start_hour"?[field("start_clock0410","Giờ nhận (24h)","text",null,{required:true,max:5})]:r.name==="end_hour"?[{...field("end_clock0410","Giờ hết (24h)","text",null,{required:true,max:5}),hidden:!this.manualEnd}]:["start_minute","end_minute"].includes(r.name)?[]:[r])
         .sort((a,b)=>["tournament_id","plan_id","start_day","start_clock0410","end_day","end_clock0410","paid_now","payment_method","note"].indexOf(a.name)-["tournament_id","plan_id","start_day","start_clock0410","end_day","end_clock0410","paid_now","payment_method","note"].indexOf(b.name)).map(r=>({...r,receiveSummary:r.name==="paid_now",receiveOptions:r.name==="note",compactClass:["start_day","start_clock0410","end_day","end_clock0410"].includes(r.name)?"sm0410-half":"sm0410-wide",hidden:!!r.hidden||r.name==="payment_method"||r.name==="tournament_id"&&this.receiveEventOptions.length<=1&&!this.draft.tournament_id}));
    }
    if(this.payment0411){rows=rows.filter(r=>r.name!=="payment_method").map(r=>({...r,paymentOptions:r.name==="payer_visit_id"||r.name==="note"&&this.directPay0411,compactClass:"sm0410-wide",hidden:!!r.hidden||["payer_visit_id","note"].includes(r.name)&&!this.advanced}));}
    if(this.rewardSetup0411){
      const schedule=["starts_at","ends_at","weekdays","start_clock","end_clock","priority","stock_day","limit_count","unique_code"];
      const ring=this.draft.kind==="ring";
      const order=["kind","fish_type_id","price_unit","amount","name","gift_name","track_stock","active",...this.fishGroupRows.map(g=>"ring_group_"+g.id),...schedule];
      rows=rows.filter(r=>r.name!=="weekdays"&&!(r.name==="kind"&&f.rewardKind)&&!(r.name==="gift_name"&&!ring)).sort((a,b)=>order.indexOf(a.name)-order.indexOf(b.name)).map(r=>({...r,rewardOptions:r.name==="starts_at",required:r.name==="name"?false:r.name==="fish_type_id"?!ring:r.required,hidden:!!r.hidden||schedule.includes(r.name)&&!this.advanced||r.name==="gift_name"&&!ring&&!this.advanced&&!this.draft.gift_name,
        label:({fish_type_id:"🐟 Loại cá",price_unit:"Đơn vị giá",amount:ring?"Giá trị (đ)":"Giá lật vợt (đ)",name:ring?"Tên khuyên (tự đặt nếu trống)":"Tên bảng giá (tự đặt nếu trống)",track_stock:"Theo dõi tồn khuyên",starts_at:"Từ ngày giờ (VN)",ends_at:"Đến ngày giờ (VN)",priority:"Độ ưu tiên",limit_count:"Giới hạn lượt thưởng"})[r.name]||r.label,
        compactClass:["fish_type_id","price_unit","starts_at","ends_at","start_clock","end_clock","priority","limit_count","track_stock","active"].includes(r.name)||r.name.startsWith("ring_group_")?"sm0410-half":"sm0410-wide"}));
    }
    return rows.filter(r=>!this.timedCatch||r.name!=="occurred_at").map(r=>{const currency=r.type==="number"&&r.step!==0.001&&(/(?:\(đ|đ\/kg|Tiền |giá bán|Tổng thỏa thuận|Thu mua|Bán thị trường|Bán lẻ)/i.test(r.label)||["amount","price","override_price","total","credit_amount","discount","surcharge","budget","deposit_amount","extra","final_total","paid","target","opening_cash","actual_cash","buy_price","retail_price","wholesale_price"].includes(r.name))&&!/Mã lượt/.test(r.label);return {...r,eventChoice:this.receive0411&&r.name==="tournament_id",clock432:["start_clock0410","end_clock0410","arrival_clock","booking_end_clock"].includes(r.name),shortDate:this.receive0411&&["start_day","end_day"].includes(r.name),shortValue:shortDay(this.draft[r.name]),currency,key:f.key+":"+r.name,value:currency?moneyInput0411(this.draft[r.name]):r.name==="start_clock0410"?this.startClock0410:r.name==="end_clock0410"?this.endClock0410:this.draft[r.name]??"",step:r.step??(r.type==="datetime-local"?60:1),isCheckbox:r.type==="checkbox",isSelect:r.type==="select",isTextarea:r.type==="textarea",options:(r.options||[]).map(o=>({...o,selected:String(this.draft[r.name]??"")===String(o.value)}))};});
  }

  setError(e){this.error=e?.jqXHR?.responseJSON?.errors?.join(" · ")||e?.responseJSON?.errors?.join(" · ")||e?.message||"Không thực hiện được. Kiểm tra kết nối và quyền truy cập.";}
  update(data){this.lastSyncedAt=Date.now();this.syncFailed=false;const oldVisitId=this.historyOpen&&this.historyScope==="current"?this.visit?.id:null;const oldRevision=this.profile?.revision;if(data.now){this.clockOffset=Date.parse(data.now)-Date.now();this.now=Date.now()+this.clockOffset;}if(String(this.data?.pond?.id)!==String(data.pond.id)){this.livePage=1;this.settingsTab="pond";this.layoutSection="nav";this.overviewOverride=null;this.resetFishLog();}this.data=data;this.pondId=String(data.pond.id);this.rememberPond(this.pondId);this.ponds=this.ponds.map(p=>p.id===data.pond.id?data.pond:p);if(!this.embedded&&this.profile&&this.selected>this.profile.seat_count)this.selected=1;if(this.limitedStaff){this.resetFishLog();this.tab="seats";this.report=null;this.finance=null;this.business=null;this.history=null;this.invHistory=null;this.clearBillBoard();}else if(this.profile&&!this.embedded&&!this.nav.some(r=>r.value===this.tab))this.tab="seats";if(oldVisitId!=null){if(String(oldVisitId)!==String(this.visit?.id))this.closeVisitHistory();else if(oldRevision!==this.profile?.revision&&!this.visitHistoryLoading)this.fetchVisitHistory(this.visitHistory?.page||1);}if(this.fishLogOpen&&this.fishLogIsToday&&this.fishLogData&&!this.fishLogLoading)void this.loadCatchLog(this.fishLogPage,true);void this.syncBillBoard();}
  reset(){this.closeVisitHistory();this.selectedCalendar=null;this.form=null;this.draft={};this.pickerQuery="";this.error="";this.notice="";}
  @action async choosePond(e){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?")){e.target.value=this.pondId;return;}
    this.reset();this.resetFishLog();this.lastSyncedAt=0;this.syncFailed=false;this.resetInv();this.clearBillBoard();this.fishHistoryData=null;this.business=null;this.busy=true;this.data=null;this.report=null;this.finance=null;this.programId="";this.financeFrom="";this.financeTo="";this.financeActor="";this.history=null;this.eventAdminModel=null;this.eventAdminId=null;this.unifiedPicker="";this.rankEventId="";this.rankData=null;this.rankMode="seat";this.pondId=e.target.value;this.headerMenu=false;this.overviewOverride=null;if(!this.pondId)this.rememberPond(null);this.tab="seats";this.selected=1;this.seatFilter="all";this.seatGroup="0";this.seatSearch="";this.mobileSeatOpen=false;
    try{if(this.pondId)this.update(await ajax(this.path+".json"));}catch(e2){this.syncFailed=true;this.setError(e2);}finally{this.busy=false;}
  }
  @action async activate(){
    if(this.locked)return;
    this.busy=true;this.error="";
    try{this.update(await ajax(this.path+"/activate.json",{type:"POST"}));this.tab="settings";this.notice="Hồ đã được kích hoạt. Thiết lập số ô và các loại ca câu trước khi sử dụng.";}catch(e){this.setError(e);}finally{this.busy=false;}
  }
  @action async refresh(){
    if(this.busy)return;
    if((this.form||this.pending)&&!window.confirm("Tải lại trạng thái từ máy chủ? Nội dung chưa lưu sẽ bị bỏ. Kiểm tra lịch sử nếu thao tác vừa rồi chưa rõ kết quả."))return;
    this.pending=null;this.reset();this.clearBillBoard();this.history=null;this.busy=true;
    try{const index=await ajax(BASE+"/list.json");this.ponds=index.ponds;this.pondAdmin=index.is_admin===true;this.defaultPond=String(index.default_pond_id||"");if(this.pondId){this.update(await ajax(this.path+".json"));if(this.tab==="reports")await this.fetchReport();if(this.tab==="finance")await this.fetchFinance();}}catch(e){this.syncFailed=true;this.setError(e);this.data=null;}finally{this.busy=false;}
  }
  @action async changeTab(tab){
    if(this.locked)return;
    if(!this.nav.some(r=>r.value===tab)){this.error="Phân hệ đã tắt.";return;}
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();this.eventAdminModel=null;this.eventAdminId=null;this.unifiedPicker="";this.tab=tab;this.mobileSeatOpen=false;this.overviewOverride=null;this.history=null;if(tab==="seats")void this.syncBillBoard();else this.clearBillBoard();
    if(tab==="reports"||tab==="finance"){this.busy=true;try{if(tab==="reports")await this.fetchReport();else await this.fetchFinance();}catch(e){this.setError(e);}finally{this.busy=false;}}
  }
  @action selectSeat(n){
    if(this.locked)return;
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();this.historyOpen=false;this.liveHistory=[];this.selected=n;
    if(!this.embedded&&!this.limitedStaff){this.mobileSeatOpen=true;if(window.matchMedia("(max-width: 760px)").matches)requestAnimationFrame(()=>document.querySelector(".sm0428-drawer-close")?.focus());}
    else if(window.matchMedia("(max-width: 760px)").matches) requestAnimationFrame(()=>document.querySelector(".sm-seat-detail")?.scrollIntoView({block:"nearest",behavior:"smooth"}));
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
    this.reset();this.programId=e.target.value;this.finance=null;this.financeFrom="";this.financeTo="";this.financeActor="";this.busy=true;
    try{await this.fetchFinance();}catch(err){this.setError(err);}finally{this.busy=false;}
  }
  @action financeDate(key,e){if(!this.locked){this[key]=e.target.value;this.finance=null;}}
  @action async loadFinance(){if(this.locked)return;this.busy=true;this.error="";try{await this.fetchFinance();}catch(e){this.setError(e);}finally{this.busy=false;}}
  @action async financePage(kind,delta){if(this.locked||!this.finance)return;this.busy=true;try{await this.fetchFinance(this.finance.page+(kind==="visit"?delta:0),this.finance.ledger_page+(kind==="ledger"?delta:0));}catch(e){this.setError(e);}finally{this.busy=false;}}
  @action toggleReceipt(id){this.receiptId=this.receiptId===id?null:id;}
  @action openForm(op,row=null){
    if(this.locked)return;
    if(this.embedded&&["receive","book","book_calendar","link_tournament"].includes(op)){
      const reason=this.eventBlockReason(row?.arrival_at?row.seat:this.selected,row?.arrival_at?row:this.booking);
      if(reason){this.error=reason;return;}
    }
    if(op==="save_member"&&(this.settingsLocked||(!row&&this.memberLimit)))return;
    if(this.profile&&!this.isOwner&&op!=="new_pond"&&!(op==="edit_catch"?this.canEditFishLog:this.extension.permissions?.includes(op))){this.error="Bạn không có quyền thực hiện thao tác này.";return;}
    if(this.archived&&!["restore_pond","new_pond"].includes(op)){this.error="Hồ lưu trữ chỉ xem lịch sử; khôi phục trước khi thao tác.";return;}
    if(this.form&&!window.confirm("Bỏ nội dung đang nhập?"))return;
    this.reset();
    if(row?.arrival_at&&["receive","cancel_booking","move_booking"].includes(op)){this.selectedCalendar=row;this.selected=row.seat;}
    const current=this.visit, b=this.booking;
    const form={op,key:++this.formSequence,rewardKind:op==="save_reward_rule"?row?.kind:null};
    let d={};
    switch(op){
      case "save_member":d={member_id:row?.id,username:row?.username||"",level:row?.level||(row?"custom":this.extension.levels?.["1"]?"1":"custom"),...Object.fromEntries((row?.permissions||this.extension.levels?.["1"]?.permissions||[]).map(k=>["perm_"+k,true]))};break;
      case "save_fish_catalog":d={id:row?.id,name:row?.name||"",catalog_group:row?.catalog_group||this.fishGroupRows.find(g=>g.id==="other")?.id||this.fishGroupRows[0]?.id||"",unit:row?.tracking_unit||((row?.catalog_group||this.fishGroupRows.find(g=>g.id==="other")?.id||this.fishGroupRows[0]?.id)==="black"?"head":"gram"),active:row?.catalog_active??true};break;
      case "save_fish_group":
      case "save_plan_group":d={group_id:row?.id,name:row?.name||"",color:row?.color||"blue"};break;
      case "inventory_type":{const f=row||this.inventoryTypes.find(x=>x.catalog_active!==false)||{};d={fish_type_id:f.id||"",unit:f.tracking_unit||(f.catalog_group==="black"?"head":"gram"),low_stock:f.tracking_unit==="head"?f.low_stock||0:kgValue(f.low_stock||0)};break;}
      case "inventory_reconcile":d={fish_type_id:row.id,lake:row.tracking_unit==="head"?row.lake||0:kgValue(row.lake||0),trang:row.tracking_unit==="gram"?kgValue(row.stock_grams):row.trang||0,reason:""};break;
      case "inventory_stock":d={fish_type_id:row?.id||this.inventoryChoices[0]?.value||"",kind:row?.stockKind||"external",units:"",grams:"",occurred_at:localTime(this.now),total:0,settle:"later",confirmed:false,party:"",note:""};break;
      case "managed_catch":if(!current)return;d={visit_id:current.id,fish_type_id:this.inventoryChoices[0]?.value||"",quantity:1,grams:"",outcome:"pending",occurred_at:localTime(this.now),note:""};break;
      case "resolve_fish":d={movement_id:row.id,outcome:"release",grams:kgValue(row.weight_grams),occurred_at:localTime(this.now),note:""};break;
      case "void_managed_catch":d={movement_id:row.id,reason:""};break;
      case "ring_stock":d={reward_rule_id:row.id,action:"add_store",quantity:1,note:""};break;
      case "save_reward_rule":d={id:row?.id,track_stock:row?.track_stock??false,...Object.fromEntries((row?.fish_group_ids||[]).map(id=>["ring_group_"+id,true])),fish_type_id:row?.fish_type_id||"",kind:row?.kind||(this.showFlip?"flip":"ring"),price_unit:row?.schedule?.price_unit||"head",name:row?.name||"",amount:row?.amount||0,gift_name:row?.gift_name||"",starts_at:localTime(row?.schedule?.starts_at),ends_at:localTime(row?.schedule?.ends_at),weekdays:row?.schedule?.weekdays||"",start_clock:row?.schedule?.start_clock||"",end_clock:row?.schedule?.end_clock||"",priority:row?.priority||0,stock_day:row?.schedule?.stock_day||false,limit_count:row?.limit_count||"",unique_code:row?.unique_code||false,active:row?.active??true};break;
      case "quick_reward":if(!current)return;d={visit_id:current.id,kind:row.kind,fish_type_id:this.inventoryAllChoices[0]?.value||"",catch_id:"",quantity:1,grams:"",reward_rule_id:"",reward_quantity:1,code:"",ring_outcome:"",override_price:"",price_reason:"",method:"later",confirmed:false,deliver:false,occurred_at:localTime(this.now),note:""};break;
      case "claim_reward":d={movement_id:row.id,fish_type_id:row.fish_type_id,reward_snapshot:row.reward_snapshot,reward_rule_id:"",quantity:1,code:"",proof:"",ring_outcome:""};break;
      case "settle_reward":d={claim_id:row.id,balance:row.balance,amount:row.visit_due>0?Math.min(row.balance,row.visit_due):row.balance,visit_due:row.visit_due,giftPending:row.giftPending,method:row.visit_due>0?"offset":"cash",deliver:false,confirmed:false};break;
      case "void_reward":d={claim_id:row.id,reason:""};break;
      case "rename_pond":d={name:this.data.pond.name,address:this.data.pond.address};break;
      case "archive_pond":d={confirm_archive:false};break;
      case "restore_pond":d={};break;
      case "book_calendar":d={seat:this.selected,tournament_id:this.bookingEvents.some(x=>x.value===this.preselectEvent)?this.preselectEvent:"",customer_id:"",guest_name:"",guest_phone:"",plan_id:this.planChoices[0]?.value||"",arrival_at:localTime(this.now+3600000),ends_at:"",deposit_amount:0,payment_method:"cash",note:""};break;
      case "batch_release":this.bulkIds=[];d={confirm_release:false,confirm_unpaid:false};break;
      case "batch_pay":this.payRows=Array.isArray(row)?row.filter(v=>v.balance>0).map(v=>({...v})):[];if(!this.payRows.length)return;d={amounts:Object.fromEntries(this.payRows.map(v=>[v.id,String(v.balance)])),payer_visit_id:"",payment_method:"cash",note:""};break;
      case "release_unpaid":d={visit_id:current?.id,confirm_unpaid:false};break;
      case "close_day":d={day:localDate(),confirmed:false,opening_cash:"",actual_cash:"",cash_reason:""};break;
      case "customer_debt_pay":d={customer_id:row.id,amount:row.debt,payment_method:"cash",note:""};break;
      case "customer_debt_adjust":d={customer_id:row.id,target:row.debt,reason:""};break;
      case "save_fish_type":d={id:row?.id,name:row?.name||"",buy_price:row?.buy_price??0,retail_price:row?.retail_price??0,wholesale_price:row?.wholesale_price??0,buy_active:row?.buy_active??true};break;
      case "fish_document":{const k=row.kind;d={kind:k,visit_id:row.visit_id||"",mode:row.mode||(k==="buy"?"trang":k==="sell"?"retail":k==="adjust"?"loss":"lake"),settle:k==="adjust"?"later":"cash",extra:0,final_total:"",paid:"",party:"",reason:"",note:"",attachment_ref:""};break;}
      case "fish_settlement":d={document_id:row.id,amount:row.balance,payment_method:"cash",canOffset:row.kind==="buy"&&!!row.visit_id};break;
      case "new_pond":d={name:"",address:"",seat_count:45,warning_minutes:30};break;
      case "configure":d={name:this.data.pond.name,address:this.data.pond.address,seat_count:this.profile.seat_count,warning_minutes:this.profile.warning_minutes};break;
      case "save_category":d={id:row?.id,name:row?.name||"",active:row?.active??true};break;
      case "save_product":d={id:row?.id,category_id:row?.category_id||this.data.categories[0]?.id||"",name:row?.name||"",unit:row?.unit||"",price:row?.price??"",active:row?.active??true};break;
      case "save_plan":d={id:row?.id,name:row?.name||"",minutes:row?.minutes||360,price:row?.price??"",group_id:row?.group_id||"",active:row?.active??true};break;
      case "save_customer":d={id:row?.id,name:row?.name||"",phone:row?.phone||"",tier:row?.tier||"",note:row?.note||"",active:row?.active??true};break;
      case "book":d={seat:this.selected,tournament_id:this.data?.full_integration_available&&this.bookingEvents.some(x=>x.value===this.preselectEvent)?this.preselectEvent:"",customer_id:"",guest_name:"",arrival_at:"",note:""};break;
      case "cancel_booking":d={booking_id:b?.id,reason:"",refund_deposit:false};break;
      case "receive":{const start=localTime(Date.now()+this.clockOffset);d={seat:this.selected,booking_id:b?.id,plan_id:(b?.plan_id&&this.planChoices.some(p=>String(p.value)===String(b.plan_id))?String(b.plan_id):this.planChoices[0]?.value)||"",customer_id:b?.customer_id?String(b.customer_id):"",save_as_customer:false,old_debt_amount:0,old_debt_method:"cash",guest_name:b?.guest_name||"",guest_phone:b?b.guest_phone||this.data.customers.find(c=>c.id===b.customer_id)?.phone||"":"",note:"",tournament_id:b?String(b.tournament_id||""):this.receiveDefaultEvent,fee_mode:"base",paid_now:false,payment_method:"cash",start_day:start.slice(0,10),start_hour:start.slice(11,13),start_minute:start.slice(14,16),end_day:start.slice(0,10),end_hour:start.slice(11,13),end_minute:start.slice(14,16)};break;}
      case "edit_guest":d={visit_id:current?.id,customer_id:current?.customer_id?String(current.customer_id):"",guest_name:current?.guest_name||"",guest_phone:current?.guest_phone||""};break;
      case "add_services":d={visit_id:current?.id};break;
      case "grant_visit_reward":if(!current)return;d={visit_id:current.id,kind:"cash",amount:"",mode:"offset",payout_method:this.rewardCanDefer?"later":"cash",note:"",gift_name:"",confirmed:false};break;
      case "move_booking":d={booking_id:b?.id,seat:this.moveChoices[0]?.value||""};break;
      case "edit_session":{const a=localTime(current?.started_at),b=localTime(current?.ends_at);d={visit_id:current?.id,start_day:a.slice(0,10),start_hour:a.slice(11,13),start_minute:a.slice(14,16),end_day:b.slice(0,10),end_hour:b.slice(11,13),end_minute:b.slice(14,16),reason:""};break;}
      case "extend":d={visit_id:current?.id,plan_id:this.planChoices[0]?.value||""};break;
      case "add_service":d={visit_id:current?.id,product_id:row?.id||this.productChoices[0]?.value||"",quantity:1};break;
      case "void_line":d={visit_id:current?.id,line_id:row.id,reason:""};break;
      case "move":d={visit_id:current?.id,seat:this.moveChoices[0]?.value||""};break;
      case "edit_catch":d={catch_id:row.id,seat:row.seat,fish_type_id:row.fish_type_id||"",species:row.fish_type_id?"":row.species||"",quantity:row.quantity,grams:kgValue(row.grams),occurred_at:localTime(row.at),note:row.note||"",reason:""};break;
      case "record_catch":d={visit_id:current?.id,occurred_at:localTime(this.now),fish_type_id:"",quantity:1,grams:"",species:"",outcome:"pending",note:""};break;
      case "void_catch":d={visit_id:current?.id,catch_id:row.id,reason:""};break;
      case "pay":form.paymentVisit=row||current;d={visit_id:(row||current)?.id,amount:(row||current)?.balance,payment_method:"cash",note:""};break;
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
    if(["book","book_calendar"].includes(op)){const a=d.arrival_at||localTime(this.now);d={...d,arrival_day:a.slice(0,10),arrival_clock:a.slice(11,16),manual_booking_end:false,booking_end_day:a.slice(0,10),booking_end_clock:a.slice(11,16)};}
    this.cart={};this.serviceGroup=op==="add_services"?"frequent":"";this.serviceExpandedGroups=[];this.serviceQuery="";this.advanced=false;this.proofExpanded0410=false;this.timeExpanded0410=false;this.cartExpanded0410=false;this.manualEnd=false;this.reportAfterReceive=false;this.proofImages=[];this.draft=d;this.shortDateAnchors={start_day:d.start_day,end_day:d.end_day};this.form=form;if(op==="quick_reward")this.refreshRewardOptions();if(op==="fish_document")this.fishRows=[this.newFishRow()];
    requestAnimationFrame(()=>{const el=document.querySelector(".sm-form");if(this.overlayForm)el?.querySelector("button:not(:disabled)")?.focus();else el?.scrollIntoView({block:"start",behavior:"smooth"});});
  }
  @action changeField(key,e){
    // Keep the native input node/caret and do not invalidate tracked state for
    // unchanged input (composition and duplicate events can emit the same value).
    if(this.locked||!this.form)return;
    const value=e.target.type==="checkbox"?e.target.checked:e.target.value;
    if(this.draft[key]===value)return;
    this.draft={...this.draft,[key]:value};
    if(this.quickReward&&["fish_type_id","catch_id","quantity","grams","reward_rule_id","reward_quantity","override_price","method","deliver","occurred_at"].includes(key))this.draft={...this.draft,confirmed:false};
    if(this.quickReward&&key==="fish_type_id")this.draft={...this.draft,reward_rule_id:"",catch_id:""};
    if(this.quickReward&&key==="catch_id"){const c=this.rewardSourceCatches.find(x=>String(x.id)===value);if(c){const f=(this.extension.types||[]).find(x=>String(x.name).trim().toLowerCase()===String(c.species).trim().toLowerCase());this.draft={...this.draft,fish_type_id:String(c.fish_type_id||f?.id||this.draft.fish_type_id),quantity:c.quantity,grams:kgValue(c.grams),reward_rule_id:""};}}
    if(this.quickReward&&["fish_type_id","catch_id","occurred_at"].includes(key))this.refreshRewardOptions();
    if(this.fishForm&&key==="mode"&&value==="wholesale")this.draft={...this.draft,visit_id:""};
    if(this.form.op==="save_member"&&key==="level"&&value!=="custom"){const p=this.extension.levels?.[value]?.permissions||[];this.draft={...Object.fromEntries(Object.entries(this.draft).filter(([k])=>!k.startsWith("perm_"))),...Object.fromEntries(p.map(k=>["perm_"+k,true]))};}
    if(this.form.op==="save_member"&&key.startsWith("perm_"))this.draft={...this.draft,level:"custom"};
    if(this.form.op==="inventory_type"&&key==="fish_type_id"){const f=this.chosenInventoryType;this.draft={...this.draft,unit:f?.tracking_unit||(f?.catalog_group==="black"?"head":"gram"),low_stock:f?.tracking_unit==="head"?f?.low_stock||0:kgValue(f?.low_stock||0)};}
    if(this.form.op==="inventory_type"&&key==="unit")this.draft={...this.draft,low_stock:0};
    if(this.expenseForm049&&key==="category"&&!["award","rung","gift"].includes(value))this.draft={...this.draft,credit_amount:0,visit_id:""};
    if(this.form.op==="save_reward_rule"&&key==="kind"){this.proofImages=[];this.draft={...this.draft,fish_type_id:"",track_stock:false};}
    if(this.form.op==="save_fish_catalog"&&key==="catalog_group"&&!this.draft.id)this.draft={...this.draft,unit:value==="black"?"head":"gram"};
    if(this.settleManaged&&["amount","method","deliver"].includes(key))this.draft={...this.draft,confirmed:false};
    if(this.rewardForm&&["kind","amount","mode","payout_method"].includes(key))this.draft={...this.draft,confirmed:false};
    if(this.form.op==="receive"&&["guest_name","guest_phone"].includes(key))this.draft={...this.draft,customer_id:"",old_debt_amount:0};
    if(this.fishForm&&key==="mode"){this.fishRows=this.fishRows.map(r=>({...r,price:this.fishPrice(r.fish_type_id)}));if(!this.fishPayChoices.some(p=>p.value===this.draft.settle))this.draft={...this.draft,settle:"later"};}
  }
  @action changeMoney(key,e){if(this.locked)return;const digits=editMoney0411(e.target,this.draft[key]);if(digits!==null)this.changeField(key,{target:{type:"text",value:digits}});}
  @action closeForm(){if(!this.locked)this.reset();}
  @action async saveAndReport(e){if(!e.currentTarget.closest("form")?.reportValidity())return;this.reportAfterReceive=true;await this.save(e);}
  @action async save(e){
    e.preventDefault();if(this.locked||!this.form||this.imageBusy)return;
    const op=this.form.op;
    if(this.embedded&&["receive","book","book_calendar","link_tournament"].includes(op)){
      const reason=this.eventBlockReason(this.draft.seat??this.selected,this.booking);
      if(reason){this.error=reason;this.reportAfterReceive=false;return;}
    }
    for(const f of this.fields.filter(x=>x.currency&&!x.hidden)){const raw=String(this.draft[f.name]??"");if(raw===""&&!f.required)continue;if(!/^\d{1,15}$/.test(raw)||Number(raw)<(f.min??0)||Number(raw)>(f.max??Number.MAX_SAFE_INTEGER)){this.error="Kiểm tra "+f.label+".";return;}}
    if(this.receive0411&&(!this.receiveClockValid0411||Number(this.draft.old_debt_amount||0)>(this.debtCustomer?.debt||0))){this.error="Kiểm tra giờ ca và số tiền thu nợ.";return;}
    if(this.directPay0411&&this.directPayInvalid0411){this.error="Kiểm tra số tiền thực thu.";return;}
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
    if(["release","release_unpaid"].includes(op)&&!window.confirm("Xác nhận trả ô? Các khoản chưa thu vẫn lưu trong công nợ."))return;
    if(op==="checkout"&&!window.confirm("Xác nhận đã thực thu "+this.checkoutTotal+" và trả ô? Hóa đơn đã thanh toán không sửa trực tiếp."))return;
    if(op==="cancel_visit"&&!window.confirm("Hủy toàn bộ lượt câu chưa thu tiền? Dữ liệu được giữ trong lịch sử."))return;
    let payload={...this.draft};
    if(op==="quick_reward"&&String(payload.catch_id).startsWith("live:")){payload.live_weighing_id=String(payload.catch_id).slice(5);delete payload.catch_id;}
    if(op==="save_reward_rule"){if(this.rewardSetup0411&&!String(payload.name||"").trim())payload.name=this.rewardDefaultName0411;payload.fish_group_ids=payload.kind==="ring"&&!payload.fish_type_id?Object.entries(payload).filter(([k,v])=>k.startsWith("ring_group_")&&v===true).map(([k])=>k.slice(11)):[];for(const k of Object.keys(payload))if(k.startsWith("ring_group_"))delete payload[k];}
    if(this.bookingForm049){payload.arrival_clock=normalizeClock432(payload.arrival_clock);if(payload.manual_booking_end)payload.booking_end_clock=normalizeClock432(payload.booking_end_clock);const valid=/^(?:[01][0-9]|2[0-3]):[0-5][0-9]$/;
      if(!payload.arrival_day||!valid.test(payload.arrival_clock)||(payload.manual_booking_end&&(!payload.booking_end_day||!valid.test(payload.booking_end_clock)))){this.error="Nhập giờ 24h dạng HH:mm, ví dụ 14:30.";return;}
      payload.arrival_at=payload.arrival_day+"T"+payload.arrival_clock;if(op==="book_calendar")payload.ends_at=payload.manual_booking_end?payload.booking_end_day+"T"+payload.booking_end_clock:"";
      for(const k of ["arrival_day","arrival_clock","manual_booking_end","booking_end_day","booking_end_clock"])delete payload[k];
    }
    if(this.expenseForm049){if(!["award","rung","gift"].includes(payload.category)){payload.credit_amount=0;payload.visit_id="";}if(!payload.tournament_id)payload.reference="";}
    if((op==="quick_reward"||op==="claim_reward")&&this.selectedClaimRule?.track_stock&&!payload.ring_outcome){this.error="Chọn tình trạng khuyên sau khi trao.";return;}
    if(op==="save_member")payload={member_id:this.draft.member_id,username:this.draft.username,permissions:Object.entries(this.draft).filter(([k,v])=>k.startsWith("perm_")&&v===true).map(([k])=>k.slice(5))};
    if(op==="inventory_type"&&payload.unit==="gram")payload.low_stock=kgGrams(payload.low_stock||0);
    if(op==="inventory_reconcile"&&!this.headUnit){payload.lake=kgGrams(payload.lake);payload.trang=kgGrams(payload.trang);}
    if(op==="inventory_stock"){if(!this.headUnit)payload.units=kgGrams(payload.units);payload.grams=kgGrams(payload.grams);}
    if(["record_catch","managed_catch","resolve_fish","quick_reward","edit_catch"].includes(op))payload.grams=kgGrams(payload.grams);
    if(op==="quick_reward"&&(!payload.reward_rule_id||(payload.method!=="later"||payload.deliver)&&!payload.confirmed)){this.error="Chọn bảng thưởng và xác nhận thực tế nếu đã trao/cấn.";return;}
    if(op==="claim_reward"&&!payload.reward_rule_id){this.error="Chọn đúng bảng thưởng.";return;}
    if(op==="settle_reward"&&!payload.confirmed){this.error="Cần xác nhận thực tế.";return;}
    if(op==="batch_release"){if(this.bulkBlocked){this.error="Chọn ô và xác nhận khách đã ra về / công nợ.";return;}payload.visit_ids=this.bulkIds;}
    if(op==="release_unpaid"&&!this.draft.confirm_unpaid){this.error="Xác nhận giữ công nợ trước khi trả ô.";return;}
    if(op==="batch_pay"){if(this.payInvalid){this.error="Kiểm tra số tiền thu từng hóa đơn.";return;}payload={items:this.payViews.map(v=>({visit_id:v.id,amount:v.amount,expected_balance:v.balance})),payer_visit_id:this.draft.payer_visit_id,payment_method:this.draft.payment_method,note:this.draft.note};if(!window.confirm("Xác nhận đã thực thu "+this.payTotalLabel+"? Giữ nguyên trạng thái các ô đang câu."))return;}
    if(op==="fish_document"){if(!this.fishRows.length||this.fishRows.some(r=>!r.fish_type_id||!(Number(String(r.kg).replace(",","."))>0))){this.error="Nhập loại cá và khối lượng.";return;}payload.items=this.fishRows.map(({key,...r})=>r);if(!window.confirm("Xác nhận ghi phiếu "+this.fishTotalLabel+" và cập nhật tồn/thu chi?"))return;}
    if(op==="customer_debt_pay"&&!window.confirm("Xác nhận đã thực nhận "+money(payload.amount)+"?"))return;
    if(op==="customer_debt_adjust"&&!window.confirm("Điều chỉnh dư nợ không phát sinh thu tiền. Tiếp tục?"))return;
    if(op==="close_day"&&!this.closingPreview){this.error="Xem trước số liệu ngày chốt.";return;}

    if(this.showClock){payload.started_at=this.startValue;payload.ends_at=this.endValue;delete payload.start_clock0410;delete payload.end_clock0410;
      if(!(Date.parse(payload.ends_at+"+07:00")>Date.parse(payload.started_at+"+07:00"))){this.error="Giờ hết ca phải sau giờ nhận ô.";return;}}
    if(op==="edit_guest"&&String(this.visit?.customer_id||"")!==String(payload.customer_id||"")){
      if(!window.confirm("Đổi liên kết khách quen cho lượt này? Hóa đơn và công nợ đi theo lượt."))return;
      payload.confirm_customer_change=true;
    }
    if(op==="add_services"){if(this.cartEmpty)return;payload.items=this.cartItems;}
    if(op==="grant_visit_reward"){
      if(this.rewardInvalid||String(this.visit?.id)!==String(this.draft.visit_id))return;
      if(this.rewardGift)payload={visit_id:this.draft.visit_id,kind:"gift",gift_name:this.draft.gift_name};
      else payload={...payload,expected_balance:this.rewardDue};
    }
    if(this.embedded&&["receive","book","book_calendar","link_tournament"].includes(op))payload.tournament_id=this.programId;
    if(this.proofForm&&this.proofImages.length)payload.private_images=this.proofImages.map(x=>x.data);
    if(op==="receive"){
      if(!this.embedded&&payload.tournament_id&&!this.receiveEventOptions.some(o=>o.value===String(payload.tournament_id))){this.error="Giải không còn nhận ô. Chọn lại chế độ.";return;}
      payload.receive_mode=payload.tournament_id?"competition":"ordinary";
    }
    this.pending=makeRequest(op,payload,this.profile.revision,newKey());
    await this.sendPending();
  }
  @action async retry(){if(!this.busy&&this.pending)await this.sendPending();}
  async sendPending(){
    const request=this.pending;this.busy=true;this.error="";
    try{
      const response=await ajax(this.path+"/command.json",{type:"POST",data:request});
      this.update(response);this.history=null;this.invHistory=null;
      if(["move","move_booking"].includes(request.operation))this.selected=Number(JSON.parse(request.payload).seat);
      this.pending=null;if(["receive_seats_batch","save_seat_locks"].includes(request.operation))this.unifiedPicker="";this.form=null;this.draft={};this.selectedCalendar=null;this.business=null;if(request.operation==="batch_pay"){this.billIds=[];this.clearBillDetail();}this.notice=operationNames[request.operation]+" thành công.";if(this.embedded)this.args.onChanged?.(this.selected);
      if(request.operation==="receive"&&this.reportAfterReceive){this.reportAfterReceive=false;requestAnimationFrame(()=>{if(!this.isDestroying)this.openCatch();});}
      if(this.tab==="reports"){try{await this.fetchReport();}catch(e){this.report=null;this.setError(e);}}
      if(this.tab==="finance"){try{await this.fetchFinance();}catch(e){this.finance=null;this.setError(e);}}
      if(this.tab==="seats"&&!["batch_pay","edit_catch","settle_reward","receive_seats_batch","save_seat_locks"].includes(request.operation)&&window.matchMedia("(max-width: 760px)").matches) requestAnimationFrame(()=>document.querySelector(".sm-seat-detail")?.scrollIntoView({block:"nearest",behavior:"smooth"}));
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
  get plans(){return (this.data?.plans||[]).map(p=>({...p,priceLabel:money(p.price),durationLabel:duration(p.minutes)}));}

  <template>
    <section class="sm-shell {{if this.embedded "sm-embedded"}}">
      {{#unless this.embedded}}<header class="sm-header sm-header-v046 sm-header-v0417">
        <div class="sm-header-main"><div class="sm-brand">SORAE MANAGER</div>
          <label class="sm-header-pond"><span class="sm-sr-only">Chọn hồ quản lý</span><select aria-label="Chọn hồ quản lý" value={{this.pondId}} disabled={{this.locked}} {{on "change" this.choosePond}}>
            <option value="">Chọn hồ quản lý</option>
            {{#each this.pondOptions key="id" as |p|}}<option value={{p.id}} selected={{p.selected}}>{{p.name}}</option>{{/each}}
          </select></label>
        </div>
        <div class="sm-header-tools"><span class="sm-sync-status {{if this.syncFailed "sm-sync-error"}}" title="Lần nhận trạng thái hồ gần nhất">{{this.headerSyncLabel}}</span><a class="sm-live-link" href="/giai-dau">🏆 Trực tiếp ↗</a><button type="button" class="btn sm-header-more" aria-label="Thao tác hồ" aria-expanded={{this.headerMenu}} {{on "click" this.toggleHeaderMenu}}>⋯</button>
          {{#if this.headerMenu}}<div class="sm-header-menu"><button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.headerAction "new")}}>＋ Hồ mới</button><button type="button" class="btn sm-btn-teal" disabled={{this.locked}} {{on "click" this.togglePondManagement}}>▦ Quản lý danh sách hồ</button><button type="button" class="btn" {{on "click" this.toggleArchivedPonds}}>{{if this.showArchivedPonds "Ẩn hồ lưu trữ" "Hiện hồ lưu trữ"}}</button><button type="button" class="btn" {{on "click" this.toggleHiddenPonds}}>{{if this.showHiddenPonds "Bỏ hiện hồ ẩn" "Hiện hồ ẩn"}}</button><button type="button" class="btn sm-btn-gray" disabled={{this.busy}} {{on "click" (fn this.headerAction "refresh")}}>↻ Tải lại</button>{{#if this.pondId}}<button type="button" class="btn sm-btn-amber" disabled={{this.locked}} {{on "click" this.setDefaultPond}}>{{this.defaultPondLabel}}</button><button type="button" class="btn sm-btn-teal" disabled={{this.locked}} {{on "click" this.shortcut}}>📲 Thêm ra màn hình chính</button><a href={{this.shortcutPath}}>Mở đường dẫn hồ</a>{{/if}}</div>{{/if}}
        </div>
      </header>
      {{/unless}}
      {{#if this.error}}<div class="sm-error" role="alert">{{this.error}}</div>{{/if}}
      {{#if this.notice}}<div class="sm-notice" role="status">{{this.notice}}</div>{{/if}}
      {{#if this.pending}}<div class="sm-alert"><button type="button" class="btn btn-primary" disabled={{this.busy}} {{on "click" this.retry}}>Gửi lại cùng yêu cầu</button></div>{{/if}}

      {{#if this.pondManagementOpen}}
        <section class="sm-panel sm0415-pond-management">
          <div class="sm-title"><h2>▦ Quản lý hồ {{if this.pondAdmin "(quản trị viên)"}}</h2><button class="btn" type="button" {{on "click" this.togglePondManagement}}>Đóng</button></div>
          <div class="sm0415-pond-filters"><label>Tìm hồ<input type="search" placeholder="Tên hồ / chủ hồ" value={{this.pondSearch}} {{on "input" this.searchPonds}} /></label><label>Trạng thái<select value={{this.pondFilter}} {{on "change" this.filterPonds}}><option value="all">Tất cả</option><option value="active">Hoạt động</option><option value="hidden">Ẩn</option><option value="archived">Lưu trữ</option></select></label></div>
          <p class="sm-alert">Ẩn chỉ thay đổi danh sách chọn. Lưu trữ khóa thao tác, tự xóa toàn bộ sau 15 ngày. Khôi phục trước hạn để giữ dữ liệu.</p>
          {{#each this.managedPonds key="id" as |p|}}
          <article class="sm0415-pond-row"><div><strong>{{p.name}} · #{{p.id}}</strong><small>{{p.owner_username}} · {{p.state}}{{#if p.expiry}} · Xóa lúc {{p.expiry}}{{/if}}</small></div><div class="sm0415-pond-actions">
            <button class="btn sm-btn-blue" type="button" disabled={{this.locked}} {{on "click" (fn this.viewManagedPond p)}}>Xem</button>
            {{#if p.hidden_from_picker}}<button class="btn sm-btn-gray" type="button" disabled={{this.locked}} {{on "click" (fn this.pondLifecycle p "show")}}>Hiện</button>{{else}}<button class="btn sm-btn-gray" type="button" disabled={{this.locked}} {{on "click" (fn this.pondLifecycle p "hide")}}>Ẩn</button>{{/if}}
            {{#if p.archived_at}}<button class="btn sm-btn-green" type="button" disabled={{this.locked}} {{on "click" (fn this.pondLifecycle p "restore")}}>Khôi phục</button>{{else}}<button class="btn sm-btn-amber" type="button" disabled={{this.locked}} {{on "click" (fn this.pondLifecycle p "archive")}}>Lưu trữ</button>{{/if}}
            {{#if this.pondAdmin}}<button class="btn sm-btn-red" type="button" disabled={{this.locked}} {{on "click" (fn this.pondLifecycle p "reset")}}>Xóa dữ liệu</button><button class="btn sm-btn-red" type="button" disabled={{this.locked}} {{on "click" (fn this.pondLifecycle p "purge")}}>Xóa hồ</button>{{/if}}
          </div></article>
          {{else}}<p>Không có hồ phù hợp.</p>{{/each}}
        </section>
      {{/if}}
      {{#if this.form}}
        {{#if this.overlayForm}}<div class="sm-modal-backdrop" aria-hidden="true"></div>{{/if}}
        <form class="sm-panel sm-form {{if this.showClock "sm-clock-form"}} {{this.formClass}} {{this.formStyle049}} {{this.compactStyle0410}} {{this.compactStyle0411}} {{if this.newSeatActionForm "sm0415-seat-action"}}" role={{if this.overlayForm "dialog"}} aria-modal={{if this.overlayForm "true"}} aria-label={{this.formTitle}} {{on "keydown" this.formKeyDown}} {{on "submit" this.save}}>
          <div class="sm-title"><h2>{{this.formTitle}}{{#if this.seatActionForm}}{{#unless this.isReceive}}{{#if this.visit.session_ca}}{{#if this.draft.visit_id}}{{#if this.draftVisitMatchesCurrent}} · {{this.visit.session_ca}}{{/if}}{{else}} · {{this.visit.session_ca}}{{/if}}{{/if}}{{/unless}}{{/if}}</h2><button type="button" class="btn" disabled={{this.locked}} {{on "click" this.closeForm}}>Đóng</button></div>
          {{#if this.overlayForm}}{{#if this.error}}<div class="sm-error" role="alert">{{this.error}}</div>{{/if}}{{#if this.pending}}<button type="button" class="btn btn-primary sm-full" disabled={{this.busy}} {{on "click" this.retry}}>Gửi lại cùng yêu cầu</button>{{/if}}{{/if}}
          {{#if this.releaseUnpaidForm}}<div class="sm-alert"><strong>Ô {{this.selected}} · {{if this.visit.guest_name this.visit.guest_name "Khách lẻ"}}</strong><p>Giữ công nợ: {{this.balanceLabel}} · Không ghi nhận thu tiền.</p></div>{{/if}}
          {{#if this.showCheckout}}<div class="sm-checkout">Phải thu: <strong>{{this.checkoutTotal}}</strong></div>{{/if}}
          {{#if this.showGiftCheckout}}<div class="sm-alert"><strong>🎁 Còn {{this.visitGiftPending}} phần quà chờ duyệt / trao.</strong><p>Trả ô không xóa quà chưa trao. Có thể quản lý lại theo lượt câu.</p>{{#if this.giftConsoleComponent}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openGiftConsole this.visit.tournament_id this.visit.id)}}>Kiểm tra quà</button>{{/if}}</div>{{/if}}
          <fieldset disabled={{this.locked}}>
            {{#if this.compactCustomer}}
              <label>Tên khách (tùy chọn)<input value={{this.draft.guest_name}} maxlength="120" {{on "input" (fn this.changeField "guest_name")}} /></label>
              <label>SĐT (riêng tư)<input type="tel" value={{this.draft.guest_phone}} maxlength="40" {{on "input" (fn this.changeField "guest_phone")}} /></label>
              <div class="sm-wide sm0411-guest-suggestions">{{#unless this.receive0411}}<small>Tên đã nhập sẽ hiển thị công khai trên giải đấu.</small>{{else}}<small>Tên có thể hiển thị công khai trong giải đấu.</small>{{/unless}}
              {{#if this.draft.customer_id}}<button class="btn btn-small" type="button" {{on "click" this.clearGuest}}>Bỏ chọn khách quen</button>{{/if}}
              {{#if this.canQuickCustomer}}<label class="sm-quick-customer"><input type="checkbox" checked={{this.draft.save_as_customer}} {{on "change" (fn this.changeField "save_as_customer")}} /><span>👥 Lưu vào danh sách khách quen</span></label>{{/if}}{{#each this.guestSuggestions key="id" as |c|}}<button type="button" class="btn sm-full" {{on "click" (fn this.chooseGuest c)}}>{{c.name}} · {{c.phone}}</button>{{/each}}</div>
            {{/if}}
            {{#if this.receiveDebt}}<div class="sm-wide sm-alert"><strong>Công nợ cũ: {{this.receiveDebtLabel}}</strong><p>Thu một phần hoặc toàn bộ ngay khi xác nhận nhận ô; để 0 nếu chưa thu.</p><label>Thu nợ (đ)<input type="text" inputmode="numeric" value={{this.oldDebtInput0411}} {{on "input" (fn this.changeMoney "old_debt_amount")}} /></label><label>Hình thức<select {{on "change" (fn this.changeField "old_debt_method")}}><option value="cash">Tiền mặt</option><option value="transfer">Chuyển khoản</option><option value="other">Khác</option></select></label></div>{{/if}}
            {{#if this.bulkForm}}
              <div class="sm-wide sm-bulk-panel">
                <p>Chọn ô có khách đã ra về, kể cả ô đang liên kết giải. Thành tích cá và công nợ được giữ lại; không hủy lượt. Ô trống, đặt trước hoặc chưa liên kết đúng lượt không được chọn.</p>
                <div class="sm-toolbar"><button type="button" class="btn sm-btn-green" {{on "click" (fn this.bulkSelect "paid")}}>Hết ca đã thu đủ</button><button type="button" class="btn sm-btn-amber" {{on "click" (fn this.bulkSelect "expired")}}>Tất cả ô hết ca</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.bulkSelect "all")}}>Tất cả ô có khách</button><button type="button" class="btn" {{on "click" (fn this.bulkSelect "clear")}}>Bỏ chọn</button></div>
                <div class="sm-legend"><span class="sm-free">Trống</span><span class="sm-occupied">Đang câu</span><span class="sm-ending">Sắp hết</span><span class="sm-late">Hết ca</span><span class="sm-reserved">Đặt trước</span><span class="sm-bulk-key">✓ Đã chọn</span></div>
                <div class="sm-seats sm-bulk-seats">{{#each this.bulkSeatRows key="number" as |s|}}<button type="button" class={{s.css}} disabled={{s.blocked}} aria-pressed={{s.checked}} title={{s.label}} aria-label={{s.label}} {{on "click" (fn this.bulkToggle s.visitId)}}><strong>{{s.number}}{{if s.checked " ✓"}}</strong>{{#if s.time}}<small>{{s.time}}</small>{{/if}}</button>{{/each}}</div>
                <div class="sm-report-grid"><div class="sm-tone-blue"><span>Đã chọn</span><strong>{{this.bulkSelected.length}} ô</strong></div><div class="sm-tone-green"><span>Đã thu đủ</span><strong>{{this.bulkPaidCount}}</strong></div><div class="sm-tone-amber"><span>Còn nợ ({{this.bulkUnpaidCount}} ô)</span><strong>{{this.bulkDebt}}</strong></div></div>
                {{#if this.bulkGiftPending}}<div class="sm-alert">🎁 Các lượt đã chọn còn {{this.bulkGiftPending}} phần quà chờ. Trả ô vẫn giữ lịch sử và quà chưa trao.</div>{{/if}}<div class="sm-bulk-list">{{#each this.bulkSelected key="id" as |v|}}<div class="sm-row"><div><strong>Ô {{v.seat}}{{#if v.session_ca}} · {{v.session_ca}}{{/if}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>Hết {{v.time}}{{#if v.tournament_active}} · 🏆 Đang liên kết giải{{/if}}{{#if v.giftPending}} · 🎁 Chờ {{v.giftPending}} phần{{/if}}</small></div><b>{{v.balanceLabel}}</b><button type="button" class="btn btn-small" {{on "click" (fn this.bulkToggle v.id)}}>Bỏ</button></div>{{else}}<p>Chưa chọn ô.</p>{{/each}}</div>
              </div>
            {{/if}}
            {{#if this.newPondForm}}<div class="sm-wide sm-alert">Tạo hồ với {{this.draft.seat_count}} ô · nhắc trước {{this.draft.warning_minutes}} phút. Sau khi lưu, hồ sẵn sàng khai báo bảng giá ca.</div>{{/if}}
            {{#if this.groupPayForm}}
              {{#if this.payment0411}}
              <div class="sm-wide sm0411-pay-list">
                <div class="sm0411-pay-head"><strong>{{this.payRows.length}} hóa đơn</strong>{{#unless this.singlePay0411}}<button type="button" class="btn sm0411-subtle" {{on "click" this.payAll}}>✓ Thu đủ tất cả</button>{{/unless}}</div>
                <small>Thu tiền không tự trả ô.</small>
                {{#each this.payViews key="id" as |v|}}<div class="sm0411-pay-row"><div><strong>Ô {{v.seat}}{{#if v.session_ca}} · {{v.session_ca}}{{/if}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>#{{v.id}} · {{if v.closed_at "Nợ cũ" "Còn thu"}} {{v.balanceLabel}}</small></div><label>Số tiền thu (đ)<input type="text" inputmode="numeric" required aria-label="Số tiền thu" value={{v.amountInput}} {{on "input" (fn this.changePayAmount v.id)}} /></label><small class="sm0411-pay-rest">Còn lại {{v.remainingLabel}}</small></div>{{/each}}
                <div class="sm-report-grid sm0411-totals"><div class="sm-tone-green"><span>Tổng thực thu</span><strong>{{this.payTotalLabel}}</strong></div><div class="sm-tone-amber"><span>Còn phải thu</span><strong>{{this.payRemainingLabel}}</strong></div></div>
              </div>
              {{else}}<div class="sm-wide"><p>Nhập số tiền thực thu từng hóa đơn. Không tự trả ô.</p>
                {{#each this.payViews key="id" as |v|}}<div class="sm-receipt sm-pay-allocation"><strong>#{{v.id}} · Ô {{v.seat}}{{#if v.session_ca}} · {{v.session_ca}}{{/if}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>{{if v.closed_at "Thu công nợ cũ" "Thanh toán giữ ô"}} · Còn {{v.balanceLabel}}</small><label>Số tiền thu (đ)<input type="text" inputmode="numeric" required value={{v.amountInput}} {{on "input" (fn this.changePayAmount v.id)}} /></label><small>Còn lại {{v.remainingLabel}}</small></div>{{/each}}
                <button type="button" class="btn sm-btn-blue" {{on "click" this.payAll}}>Thu đủ tất cả</button>
                <div class="sm-report-grid"><div class="sm-tone-green"><span>Tổng thực thu</span><strong>{{this.payTotalLabel}}</strong></div><div class="sm-tone-amber"><span>Còn phải thu sau giao dịch</span><strong>{{this.payRemainingLabel}}</strong></div></div>
              </div>{{/if}}
            {{/if}}
            {{#if this.directPay0411}}<div class="sm-wide sm0411-pay-head sm-tone-blue"><strong>Ô {{this.directPayVisit0411.seat}} · {{if this.directPayVisit0411.guest_name this.directPayVisit0411.guest_name "Khách lẻ"}}</strong><b>{{this.directPayDue0411}}</b></div>{{/if}}
            {{#if this.rewardSetup0411}}<div class="sm-wide sm0411-pay-head sm-tone-teal"><small>{{if this.ringPhotoForm "◇ Khuyên · áp dụng loại cá hoặc nhóm cá" "↻ Lật vợt · giá theo con hoặc kg"}}</small></div>{{/if}}
            {{#if this.fishForm}}<div class="sm-wide sm-fish-lines"><h3>Chi tiết loại cá</h3>{{#each this.fishRowViews key="key" as |r|}}<div class="sm-fish-row"><label>Loại cá<select required {{on "change" (fn this.fishField r.key "fish_type_id")}}>{{#each r.options key="id" as |t|}}<option value={{t.id}} selected={{t.selected}}>{{t.name}}</option>{{/each}}</select></label><label>Kg<input required type="number" min="0.001" step="0.001" value={{r.kg}} {{on "input" (fn this.fishField r.key "kg")}} /></label><label>Giá/kg<input required type="text" inputmode="numeric" value={{r.priceInput}} {{on "input" (fn this.fishPriceInput r.key)}} /></label><label>Số con (nếu có)<input type="number" min="0" step="1" value={{r.count}} {{on "input" (fn this.fishField r.key "count")}} /></label>{{#if r.linkCatch}}<label>Mã báo cá #<input type="number" min="1" required value={{r.catch_movement_id}} {{on "input" (fn this.fishField r.key "catch_movement_id")}} /></label>{{/if}}<b>{{r.amount}}</b><button type="button" class="btn btn-small" {{on "click" (fn this.removeFishRow r.key)}}>Bỏ dòng</button></div>{{/each}}<button type="button" class="btn" {{on "click" this.addFishRow}}>+ Loại cá</button><div class="sm-total"><span>Tổng phiếu</span><strong>{{this.fishTotalLabel}}</strong></div></div>{{/if}}
            {{#if this.servicePicker}}<div class="sm-wide sm-service-picker">
              <div class="sm-order-visit"><strong>Ô {{this.selected}} · {{if this.visit.guest_name this.visit.guest_name "Khách lẻ"}}</strong><small>Nhận {{this.visitStart}} · Hết ca {{this.visitEnd}}</small></div>
              <input type="search" aria-label="Tìm sản phẩm dịch vụ" placeholder="Tìm tên sản phẩm..." value={{this.serviceQuery}} {{on "input" this.searchServices}} />
              <div class="sm-groups">{{#each this.serviceGroups key="value" as |g|}}<button type="button" class="btn {{g.css}} {{if g.selected "sm-group-selected"}}" aria-pressed={{g.selected}} disabled={{g.inactive}} {{on "click" (fn this.setGroup g.value)}}>{{g.label}}</button>{{/each}}</div>
              <div class="sm-service-products">{{#each this.serviceSections key="id" as |g|}}<section class="sm0417-service-section">{{#if g.collapsible}}<button type="button" class="btn sm0417-group-head" aria-expanded={{g.open}} {{on "click" (fn this.toggleServiceSection g.id)}}><span>{{g.label}} · {{g.count}}</span><span>{{if g.open "▾" "▸"}}</span></button>{{/if}}{{#if g.open}}{{#each g.rows key="id" as |p|}}<div class="sm-row sm-service-product {{p.tone}}"><div><strong>{{p.icon}} {{p.name}}</strong><small>{{p.priceLabel}} / {{p.unit}}</small>{{#unless p.none}}<b>{{p.total}}</b>{{/unless}}</div><button type="button" class="btn sm-btn-red" disabled={{p.none}} aria-label="Bớt {{p.name}}" {{on "click" (fn this.adjustProduct p.id -1)}}>−</button><b>{{p.quantity}}</b><button type="button" class="btn sm-btn-green" aria-label="Thêm {{p.name}}" {{on "click" (fn this.adjustProduct p.id 1)}}>+</button></div>{{/each}}{{/if}}</section>{{else}}<p>Không có sản phẩm đang bán phù hợp.</p>{{/each}}</div>
              <div class="sm-cart-summary"><button type="button" class="btn sm0410-disclosure" aria-expanded={{this.cartExpanded0410}} {{on "click" this.toggleCart0410}}>{{if this.cartExpanded0410 "▾" "▸"}} 🛒 Đã chọn ({{this.cartItems.length}} loại) · {{this.cartTotal}}</button><div hidden={{unless this.cartExpanded0410 true}}>{{#each this.cartViews key="product_id" as |p|}}<div class="sm-row sm0417-cart-row"><div><strong>{{p.name}}</strong><small>{{p.total}}</small></div><button type="button" class="btn sm-btn-red" aria-label="Bớt {{p.name}}" {{on "click" (fn this.adjustProduct p.product_id -1)}}>−</button><b>{{p.quantity}}</b><button type="button" class="btn sm-btn-green" aria-label="Thêm {{p.name}}" disabled={{unless p.active true}} {{on "click" (fn this.adjustProduct p.product_id 1)}}>+</button></div>{{else}}<small>Chưa chọn dịch vụ.</small>{{/each}}</div></div>
            </div>{{/if}}
            {{#if this.rewardForm}}<div class="sm-wide sm-order-visit"><strong>Ô {{this.selected}} · {{if this.visit.guest_name this.visit.guest_name "Khách lẻ"}}</strong><small>Còn phải thu {{this.balanceLabel}}</small></div>{{/if}}
            {{#if this.showPicker}}<label>{{if this.productPicker "Tìm sản phẩm" "Tìm khách quen"}}<input type="search" value={{this.pickerQuery}} {{on "input" this.searchPicker}} /></label>{{/if}}
            {{#if this.bookingForm049}}<div class="sm-wide sm049-form-banner sm-tone-blue"><strong>📅 Đặt trước / giữ ô</strong><small>Giữ ô nhanh không thu cọc; đặt theo lịch sử dụng giá ca đã chọn.</small></div>{{/if}}{{#if this.quickReward}}<div class="sm-wide sm049-form-banner sm-tone-teal"><strong>Ô {{this.selected}} · {{if this.visit.guest_name this.visit.guest_name "Khách lẻ"}}</strong><small>Còn thu {{this.balanceLabel}}</small>{{#unless this.compact0410}}<button type="button" class="btn sm-btn-gray" {{on "click" this.toggleAdvanced}}>{{if this.advanced "− Thu gọn ghi chú / đổi giá" "+ Ghi chú / đổi giá"}}</button>{{/unless}}</div>{{/if}}{{#if this.editingCatch}}<small class="sm-wide">Sửa đúng báo cá cũ. Đổi ô hoặc giờ chỉ khi xác định được lượt câu tương ứng; dữ liệu thưởng/tồn đã xử lý được bảo vệ.</small>{{/if}}{{#if this.isClockEdit}}{{#if this.compact0410}}
              <div class="sm-wide sm0410-timepair sm-tone-blue"><strong>◷ Nhận ô</strong><label>Ngày<input type="text" inputmode="numeric" placeholder="DD/MM" maxlength="5" pattern="[0-9]{2}/[0-9]{2}" required value={{this.startShortDay}} {{on "input" (fn this.changeShortDay "start_day")}} /></label><label>Giờ (24h)<input type="text" required pattern="(?:[01][0-9]|2[0-3]):[0-5][0-9]" maxlength="5" value={{this.startClock0410}} {{on "input" (fn this.changeField "start_clock0410")}} /></label></div>
              <div class="sm-wide sm0410-timepair sm-tone-amber"><strong>◷ Hết ca</strong><label>Ngày<input type="text" inputmode="numeric" placeholder="DD/MM" maxlength="5" pattern="[0-9]{2}/[0-9]{2}" required value={{this.endShortDay}} {{on "input" (fn this.changeShortDay "end_day")}} /></label><label>Giờ (24h)<input type="text" required pattern="(?:[01][0-9]|2[0-3]):[0-5][0-9]" maxlength="5" value={{this.endClock0410}} {{on "input" (fn this.changeField "end_clock0410")}} /></label></div>
            {{/if}}{{/if}}
            {{#if this.compact0410}}{{#unless this.servicePicker}}{{#unless this.isClockEdit}}<button type="button" class="btn sm-wide sm0410-disclosure" aria-expanded={{this.advanced}} {{on "click" this.toggleAdvanced}}>{{if this.advanced "▾" "▸"}} {{if this.quickReward "Thông tin bổ sung / đổi giá" "Ghi chú tùy chọn"}}</button>{{/unless}}{{/unless}}{{/if}}
            {{#each this.fields key="key" as |f|}}
              {{#if f.paymentOptions}}{{#if this.directPay0411}}<div class="sm-wide sm0411-pay-head sm-tone-amber"><span>Còn phải thu sau giao dịch</span><strong>{{this.directPayRemaining0411}}</strong></div>{{/if}}{{#if this.payment0411}}<div class="sm-wide"><small>Hình thức thanh toán</small><div class="sm0411-methods">{{#each this.paymentMethods0411 key="value" as |m|}}<button type="button" class="btn {{if m.selected "sm0411-current"}}" aria-pressed={{m.selected}} {{on "click" (fn this.selectMethod0411 m.value)}}>{{m.label}}</button>{{/each}}</div></div><button type="button" class="btn sm-wide sm0410-disclosure" aria-expanded={{this.advanced}} {{on "click" this.toggleAdvanced}}>{{if this.advanced "▾" "▸"}} Người trả / ghi chú</button>{{/if}}{{/if}}
              {{#if f.rewardOptions}}{{#if this.rewardSetup0411}}<button type="button" class="btn sm-wide sm0410-disclosure" aria-expanded={{this.advanced}} {{on "click" this.toggleAdvanced}}>{{if this.advanced "▾" "▸"}} Lịch áp dụng &amp; tùy chọn nâng cao</button>{{#if this.advanced}}<div class="sm-wide"><small>Ngày áp dụng (không chọn = mọi ngày)</small><div class="sm0411-days">{{#each this.scheduleDays0411 key="value" as |d|}}<button type="button" class="btn {{if d.selected "sm0411-current"}}" aria-pressed={{d.selected}} {{on "click" (fn this.toggleScheduleDay0411 d.value)}}>{{d.label}}</button>{{/each}}</div></div>{{/if}}{{/if}}{{/if}}
              {{#if f.receiveSummary}}{{#if this.receive0411}}<div class="sm-wide sm0411-pay-head sm-tone-blue"><div><small>Hết ca · {{this.receiveDuration0411}}</small><strong>{{this.receiveEndLabel}}</strong></div><button type="button" class="btn sm0411-subtle" {{on "click" this.toggleEnd}}>{{if this.manualEnd "Tự tính" "✎ Sửa giờ"}}</button></div>{{/if}}{{/if}}
              {{#if f.receiveOptions}}{{#if this.receive0411}}{{#if this.draft.paid_now}}<div class="sm-wide sm0411-methods">{{#each this.paymentMethods0411 key="value" as |m|}}<button type="button" class="btn {{if m.selected "sm0411-current"}}" aria-pressed={{m.selected}} {{on "click" (fn this.selectMethod0411 m.value)}}>{{m.label}}</button>{{/each}}</div>{{/if}}{{/if}}{{#if this.receive0411}}<button type="button" class="btn sm-wide sm0410-disclosure" aria-expanded={{this.advanced}} {{on "click" this.toggleAdvanced}}>{{if this.advanced "▾" "▸"}} Ghi chú</button>{{/if}}{{/if}}
              {{#if f.isCheckbox}}
                <label class="sm-check {{f.compactClass}}" hidden={{f.hidden}}><input type="checkbox" data-sm-field={{f.name}} checked={{f.value}} {{on "change" (fn this.changeField f.name)}} />{{f.label}}</label>
              {{else}}
                {{#if f.eventChoice}}<div class="sm-wide" hidden={{f.hidden}}><small>{{f.label}}</small><div class="sm431-program-options" role="group" aria-label="Giải đấu / sự kiện">{{#each f.options key="value" as |o|}}<button type="button" class="btn {{if o.value "sm432-match" "sm432-normal"}} {{if o.selected "sm432-picked"}}" aria-pressed={{if o.selected "true" "false"}} {{on "click" (fn this.chooseReceiveProgram o.value)}}>{{o.label}}{{if o.selected " ✓"}}</button>{{/each}}</div></div>{{else}}<label class={{f.compactClass}} hidden={{f.hidden}}>{{f.label}}
                  {{#if f.isSelect}}
                    <select data-sm-field={{f.name}} required={{unless f.hidden f.required}} value={{f.value}} {{on "change" (fn this.changeField f.name)}}>
                      {{#each f.options key="value" as |o|}}<option value={{o.value}} selected={{o.selected}}>{{o.label}}</option>{{/each}}
                    </select>
                  {{else if f.isTextarea}}
                    <textarea data-sm-field={{f.name}} rows="2" maxlength={{f.max}} value={{f.value}} {{on "input" (fn this.changeField f.name)}}></textarea>
                  {{else}}
                    {{#if f.shortDate}}<input type="text" inputmode="numeric" placeholder="DD/MM" maxlength="5" pattern="[0-9]{2}/[0-9]{2}" value={{f.shortValue}} required={{unless f.hidden f.required}} {{on "input" (fn this.changeShortDay f.name)}} />{{else if f.stepper}}<div class="sm0410-step"><button type="button" class="btn" aria-label="Giảm số lượng" {{on "click" (fn this.stepField0410 f.name -1)}}>−</button><input data-sm-field={{f.name}} type="number" value={{f.value}} required={{unless f.hidden f.required}} min={{f.min}} max={{f.max}} step="1" {{on "input" (fn this.changeField f.name)}} /><button type="button" class="btn sm-btn-green" aria-label="Tăng số lượng" {{on "click" (fn this.stepField0410 f.name 1)}}>+</button></div>{{else if f.currency}}<input data-sm-field={{f.name}} type="text" inputmode="numeric" value={{f.value}} required={{unless f.hidden f.required}} {{on "input" (fn this.changeMoney f.name)}} />{{else if f.clock432}}<input data-sm-field={{f.name}} type="text" inputmode="text" maxlength="5" value={{f.value}} required={{unless f.hidden f.required}} {{on "input" (fn this.changeField f.name)}} {{on "blur" (fn this.normalizeReceiveClock f.name)}} />{{else}}<input data-sm-field={{f.name}} type={{f.type}} value={{f.value}} required={{unless f.hidden f.required}} min={{f.min}} max={{f.max}} maxlength={{f.max}} step={{f.step}} {{on "input" (fn this.changeField f.name)}} />{{/if}}
                  {{/if}}
                </label>{{/if}}
                {{#if f.rewardPresets}}<div class="sm-wide sm0410-presets">{{#each this.rewardQuick key="value" as |r|}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.setRewardAmount r.value)}}>{{r.label}}</button>{{/each}}</div>{{/if}}
              {{/if}}
            {{/each}}
            {{#if this.bookingForm049}}{{#if this.draft.plan_id}}{{#unless this.draft.manual_booking_end}}<div class="sm-wide sm049-form-banner sm-tone-green">🕒 Hết ca dự kiến: {{this.bookingEndEstimate}}</div>{{/unless}}{{/if}}{{/if}}
            {{#if this.isClockEdit}}<div class="sm-wide sm0410-timebox"><strong>Thời lượng {{this.editDuration}}</strong>{{#if this.compact0410}}<button type="button" class="btn sm0410-disclosure" aria-expanded={{this.timeExpanded0410}} {{on "click" this.toggleTime0410}}>{{if this.timeExpanded0410 "▾" "▸"}} Chỉnh nhanh</button>{{/if}}<div class="sm-toolbar" hidden={{if this.compact0410 (unless this.timeExpanded0410 true)}}><button type="button" class="btn sm-btn-amber" {{on "click" (fn this.shiftTime "end" -30)}}>−30p</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "end" 15)}}>+15p</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "end" 30)}}>+30p</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "end" 60)}}>+60p</button></div></div>{{/if}}
            {{#if this.timedCatch}}<div class="sm-wide sm0410-timebox">{{#if this.compact0410}}<div class="sm-row"><span>◷ {{this.catchTimeLabel0410}}</span><button type="button" class="btn sm-btn-gray" aria-expanded={{this.timeExpanded0410}} {{on "click" this.toggleTime0410}}>✎ Sửa giờ</button></div>{{/if}}<div class="sm-toolbar" hidden={{if this.compact0410 (unless this.timeExpanded0410 true)}}><label>Ngày lên cá<input type="date" required value={{this.catchDay}} {{on "input" this.catchDate}} /></label><label>Giờ (24h, HH:mm)<input type="text" inputmode="text" pattern="(?:[01][0-9]|2[0-3]):[0-5][0-9]" required maxlength="5" placeholder="14:30" value={{this.catchHour}} {{on "input" this.catchClock}} /></label><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "now" 0)}}>Hiện tại</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "catch" -5)}}>−5p</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "catch" -10)}}>−10p</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "catch" -15)}}>−15p</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.shiftTime "catch" -30)}}>−30p</button></div></div>{{/if}}
            {{#if this.quickReward}}<small class="sm-wide">{{this.rewardOptionsState}}</small><div class="sm-wide sm-report-grid sm0410-reward-summary">{{#if this.quickSample0410}}<div class="sm-tone-purple"><img class="sm049-ring-photo" src={{this.quickSample0410}} alt="Ảnh khuyên" /><span>{{if this.quickGift0410 "Quà hiện vật" "Ảnh mẫu khuyên"}}</span>{{#if this.quickGift0410}}<strong>{{this.quickGift0410}}</strong>{{/if}}</div>{{else if this.quickGift0410}}<div class="sm-tone-purple"><span>Quà hiện vật</span><strong>{{this.quickGift0410}}</strong></div>{{/if}}<div class="sm-tone-purple"><span>Tổng dự kiến</span><strong>{{this.quickRewardSummary.total}}</strong></div><div class="sm-tone-teal"><span>Cấn dự kiến</span><strong>{{this.quickRewardSummary.credit}}</strong></div><div class="sm-tone-amber"><span>{{if this.quickPayout0410.hasPayout "Hồ trả khách (dự kiến)" "Hồ phải trả khách"}}</span><strong>{{this.quickPayout0410.payout}}</strong></div><div class="sm-tone-blue"><span>Khách còn phải trả</span><strong>{{this.quickPayout0410.afterDue}}</strong></div></div><small class="sm-wide">Máy chủ kiểm tra mức giá và thời điểm; dư thưởng không tự ghi thực chi.</small>{{/if}}
            {{#if this.proofForm}}<div class="sm-wide sm047-proof">{{#if this.compactProof0411}}<button type="button" class="btn sm0410-disclosure" aria-expanded={{this.proofExpanded0410}} {{on "click" this.toggleProof0410}}>{{if this.proofExpanded0410 "▾" "▸"}} 📎 Ảnh tùy chọn ({{this.proofImages.length}})</button>{{/if}}<div hidden={{if this.compactProof0411 (unless this.proofExpanded0410 true)}}><label class="sm048-camera">📷 Chụp ảnh (tùy chọn)<input type="file" accept="image/*" capture="environment" {{on "change" this.chooseProof}} /></label><label>📎 {{if this.avatarForm "Ảnh đại diện (tùy chọn)" (if this.ringPhotoForm "Ảnh mẫu khuyên (tùy chọn)" "Ảnh chứng từ (tùy chọn)")}}<input type="file" accept="image/*" multiple={{unless this.avatarForm true}} {{on "change" this.chooseProof}} /></label>{{#if this.imageBusy}}<p>Đang xử lý ảnh…</p>{{/if}}{{#if this.ringPhotoForm}}{{#if this.ringSample}}<img class="sm049-ring-photo" src={{this.ringSample}} alt="Ảnh khuyên hiện tại" />{{/if}}{{/if}}{{#if this.avatarForm}}{{#if this.currentAvatar}}<img class="sm047-avatar" src={{this.currentAvatar}} alt="Ảnh hiện tại" />{{/if}}{{/if}}{{#each this.proofImages key="key" as |img|}}<div class="sm047-thumb"><img src={{img.url}} alt="Ảnh chờ lưu" /><button type="button" class="btn sm-btn-red" {{on "click" (fn this.removeProof img.key)}}>Bỏ</button></div>{{/each}}</div></div>{{/if}}
            {{#if this.rewardForm}}{{#unless this.rewardGift}}<div class="sm-wide">
              {{#unless this.compact0410}}<div class="sm-toolbar">{{#each this.rewardQuick key="value" as |r|}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.setRewardAmount r.value)}}>{{r.label}}</button>{{/each}}</div>{{/unless}}
              <div class="sm-report-grid"><div class="sm-tone-purple"><span>Cấn trừ hóa đơn</span><strong>{{this.rewardCreditLabel}}</strong></div><div class="sm-tone-amber"><span>{{this.rewardCashTitle}}</span><strong>{{this.rewardCashLabel}}</strong></div><div class="sm-tone-green"><span>Còn phải thu sau khi tặng</span><strong>{{this.rewardRemainingLabel}}</strong></div></div>
              {{#if this.rewardNeedsPayout}}<p class="sm-alert">{{if this.rewardDeferred "Phần chênh lệch lưu công nợ hồ phải trả khách; chưa ghi thực chi." "Xác nhận đã trả phần chênh lệch cho cần thủ."}}</p>{{/if}}
              <label class="sm-check"><input type="checkbox" checked={{this.draft.confirmed}} {{on "change" (fn this.changeField "confirmed")}} />{{if this.rewardDeferred "Xác nhận ghi thưởng và phần đã cấn trừ; tiền chưa trả vẫn là công nợ" "Xác nhận đã trao tiền / cấn trừ theo số liệu trên"}}</label>
            </div>{{/unless}}{{/if}}
            {{#if this.stockPreview}}<div class="sm-wide sm-report-grid"><div class="sm-tone-teal"><span>Cá trong hồ · trước → sau (dự kiến)</span><strong>{{this.stockPreview.lakeBefore}} → {{this.stockPreview.lakeAfter}}</strong></div><div class="sm-tone-blue"><span>Cá trong tráng · trước → sau (dự kiến)</span><strong>{{this.stockPreview.trangBefore}} → {{this.stockPreview.trangAfter}}</strong></div></div>{{/if}}{{#if this.settleManaged}}<div class="sm-wide sm-alert">Còn phải thu của lượt: {{this.settlementDue}} · Phần thưởng còn phải trả sau thao tác này: {{this.settlementRemaining}}. Nếu tiền thưởng vượt số phải thu, trả phần chênh lệch riêng hoặc để lại phải trả.</div>{{/if}}
            {{#if this.closingForm}}<div class="sm-wide"><button type="button" class="btn sm-btn-blue" {{on "click" this.previewClose}}>Xem trước sổ ngày đã chọn</button>{{#if this.closingPreview}}<div class="sm-report-grid">{{#each this.businessSummary key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div><p class="sm-alert">{{#if this.cashCount}}Tiền mặt dự kiến {{this.cashCount.expected}} · Chênh lệch {{this.cashCount.variance}} · {{/if}}Ô còn mở: {{this.closingPreview.open_visits}} · Nợ cũ: {{this.closingDebtLabel}} · Chốt sổ không tự trả ô, không xóa nợ. Số liệu là ảnh chụp tại thời điểm chốt.</p>{{/if}}</div>{{/if}}
            {{#if this.rewardSetup0411}}{{#if this.rewardStock0411}}<div class="sm-wide sm0411-pay-head"><small>Trong hồ: {{this.rewardStock0411.ring_lake}} · Trong kho: {{this.rewardStock0411.ring_store}}</small></div>{{/if}}{{/if}}
            {{#if this.isReceive}}{{#unless this.receive0411}}<div class="sm-wide"><strong>Hết ca: {{this.endLabel}}</strong> <button type="button" class="btn btn-small" {{on "click" this.toggleEnd}}>{{if this.manualEnd "Tự tính" "Sửa giờ hết"}}</button><button type="button" class="btn btn-small" {{on "click" this.toggleAdvanced}}>Tùy chọn bổ sung</button></div>{{/unless}}{{/if}}
          </fieldset>
          <button class="btn btn-primary sm-full {{if this.isReceive (if this.draft.tournament_id "sm432-confirm-match")}}" type="submit" disabled={{this.saveBlocked}}>{{this.saveLabel}}</button>
          {{#if this.isReceive}}{{#if this.embedded}}<button type="button" class="btn sm-full" disabled={{this.locked}} {{on "click" this.saveAndReport}}>Nhận ô &amp; báo cá</button>{{/if}}{{/if}}
        </form>
      {{/if}}

      {{#if this.data}}
        {{#if this.profile}}
          {{#if this.limitedStaff}}
            <section class="sm-panel"><h2>Điều hành được chia sẻ</h2><p>Chỉ hiển thị các ô và nghiệp vụ được cấp quyền. Không hiển thị báo cáo toàn hồ hoặc danh sách khách quen.</p>
              <div class="sm-seats">{{#each this.seats key="number" as |s|}}<button class={{s.css}} type="button" disabled={{this.locked}} {{on "click" (fn this.selectSeat s.number)}}><strong>{{s.number}}</strong>{{#if s.time}}<small>{{s.time}}</small>{{/if}}</button>{{/each}}</div>
              {{#if this.visit}}<h3>Ô {{this.selected}}</h3>{{#if this.cashStaff}}<p>Còn phải thu: <strong>{{this.balanceLabel}}</strong></p>{{/if}}{{#if this.operationalStaff}}<div class="sm-actions">{{#each this.limitedQuick key="id" as |q|}}<button type="button" class="btn {{q.tone}}" disabled={{q.disabled}} {{on "click" (fn this.runQuick q.id)}}><span aria-hidden="true">{{q.icon}}</span> {{q.label}}</button>{{/each}}</div>{{else if this.limitedCanCatch}}<div class="sm-actions">{{#each this.limitedQuick key="id" as |q|}}<button type="button" class="btn {{q.tone}}" disabled={{q.disabled}} {{on "click" (fn this.runQuick q.id)}}><span aria-hidden="true">{{q.icon}}</span> {{q.label}}</button>{{/each}}</div>{{/if}}{{else if this.limitedCanReceive}}<button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "receive" null)}}>Nhận ô</button>{{/if}}
            </section>
          {{else}}
          {{#unless this.embedded}}<div class="sm-overview-v046"><button class="btn sm-overview-toggle" type="button" aria-expanded={{this.overviewOpen}} {{on "click" this.toggleOverview}}><span>▥ Tổng quan hồ</span><span>{{if this.overviewOpen "Thu gọn ▴" "Mở rộng ▾"}}</span></button>
          <div class="sm-kpis">
            <div class="sm-tone-green"><span>Đã thu hôm nay</span><strong>{{this.paid}}</strong></div>
            <div class="sm-tone-blue"><span>Đang câu</span><strong>{{this.occupied}} / {{this.profile.seat_count}}</strong></div>
            <div class="sm-tone-amber"><span>Chưa thu</span><strong>{{this.unpaid}}</strong></div>
            <div class="sm-tone-amber"><span>Sắp / đã hết ca</span><strong>{{this.ending}} ô</strong></div>
          </div>{{#if this.showSeats}}{{#unless this.archived}}{{#if this.showCloseAdd}}<div class="sm0428-close-day"><button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "close_day" null)}}>▣ Chốt sổ cuối ngày</button></div>{{/if}}{{/unless}}{{/if}}{{#if this.overviewOpen}}{{#each this.dashboardGroups key="id" as |g|}}<details open class="sm047-dashboard"><summary>{{g.label}}</summary><div class="sm-report-grid">{{#each g.rows key="label" as |r|}}<div class={{r.tone}}><span>{{r.icon}} {{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div></details>{{/each}}{{/if}}</div>
          <nav class="sm-nav sm-nav-v045 sm-nav-v046" aria-label="Phân hệ">
            {{#each this.nav key="value" as |t|}}<button type="button" class="btn {{t.tone}} {{if t.active 'sm-active'}}" aria-pressed={{t.active}} disabled={{this.locked}} {{on "click" (fn this.changeTab t.value)}}><span aria-hidden="true">{{t.icon}}</span> {{t.label}}</button>{{/each}}
          </nav>
          {{#if this.archived}}<div class="sm-alert">Hồ đã lưu trữ · chỉ xem lịch sử. {{#if this.data.pond.purge_at}}Xóa vĩnh viễn vào {{this.archiveExpiry}}.{{/if}} Vào Thiết lập để khôi phục trước hạn.</div>{{/if}}
          {{#if this.showSeats}}{{#if this.activeEvents.length}}<section class="sm-live-active"><button type="button" class="btn sm-full" aria-expanded={{this.eventCardOpen}} {{on "click" this.toggleEventCard}}>🏆 Giải đấu đang diễn ra · {{this.activeEvents.length}} {{if this.eventCardOpen "▴" "▾"}}</button>{{#each this.activeEvents key="id" as |event|}}<div class="sm-active-event"><div><strong>{{event.title}}</strong> <span class="sm-status-chip" data-status={{event.status}}>{{event.stateLabel}}</span>{{#if this.eventCardOpen}}<small>{{event.startLabel}}: {{event.time}} · {{event.endLabel}}: {{event.endTime}}</small>{{/if}}</div>{{#if this.eventCardOpen}}{{#if this.giftConsoleComponent}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openGiftConsole event.id null)}}>🎁 Quà</button>{{/if}}{{#if this.eventAdminComponent}}<button type="button" class="btn sm-btn-blue" {{on "click" (fn this.openEventAdmin event.id)}}>Quản lý giải</button>{{else}}<a class="btn" href={{event.path}}>Quản lý giải</a>{{/if}}{{/if}}</div>{{/each}}</section>{{/if}}{{/if}}
          {{/unless}}
          {{#if this.showSeats}}
            <div class="{{if this.embedded "sm-embedded-workspace" "sm-workspace"}}">
              {{#unless this.embedded}}<section class="sm-panel sm-grid-panel">
                <div class="sm-title sm431-map-heading"><h2>▦ Sơ đồ {{this.profile.seat_count}} ô câu</h2>{{#if this.canUnified}}<button type="button" class="btn sm-btn-gray" disabled={{this.locked}} {{on "click" (fn this.openUnified "lock")}}>🔒 Khóa ô</button>{{/if}}<button type="button" class="btn" title="Cập nhật" aria-label="Cập nhật sơ đồ" disabled={{this.locked}} {{on "click" this.refresh}}>↻</button></div>
                <div class="sm431-map-actions">{{#if this.canUnified}}<button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openUnified "receive")}}>+ Nhận ô hàng loạt</button>{{/if}}{{#unless this.archived}}{{#if this.showBookingAdd}}<button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "book_calendar" null)}}>+ Đặt ô theo lịch</button>{{/if}}{{#if this.showBulkAdd}}<button type="button" class="btn sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "batch_release" null)}}>↪ Trả ô hàng loạt</button>{{/if}}{{/unless}}</div>
                <div class="sm0428-seat-tabs sm431-status">{{#each this.seatStateTabs key="key" as |t|}}<button type="button" class={{t.tone}} aria-pressed={{t.active}} disabled={{this.locked}} {{on "click" (fn this.setSeatFilter t.key)}}><span><span aria-hidden="true">{{t.icon}}</span> {{t.label}}</span><strong data-zero={{if t.count "false" "true"}}>{{t.count}}</strong></button>{{/each}}</div>
                <div class="sm431-range"><span>Hiển thị ô:</span>{{#each this.seatGroups key="key" as |g|}}<button type="button" class="btn" aria-pressed={{g.active}} {{on "click" (fn this.setSeatGroup g.key)}}>{{g.label}}</button>{{/each}}</div>
                {{#if this.isOwner}}{{#if this.activeEvents.length}}<div class="sm432-rank-card"><div class="sm432-rank-head">{{#if this.multipleRankEvents}}<select aria-label="Giải đang xem" {{on "change" this.rankChoose}}>{{#each this.rankOptions as |r|}}<option value={{r.id}} selected={{r.selected}}>{{r.title}}</option>{{/each}}</select>{{else}}<strong class="sm431-active-event">🏆 {{this.rankEvent.title}}</strong>{{/if}}<button class="btn" type="button" aria-expanded={{this.rankExpanded}} {{on "click" this.toggleRankExpanded}}>{{if this.rankExpanded "Thu gọn ▴" "Mở rộng ▾"}}</button></div><small>{{this.rankEvent.stateLabel}}</small>{{#if this.rankExpanded}}<div class="sm432-rank-modes">{{#each this.rankModes as |r|}}<button type="button" class="btn sm432-rank-{{r.key}} {{if r.active "sm432-picked"}}" aria-pressed={{if r.active "true" "false"}} {{on "click" (fn this.changeRankMode r.key)}}>{{r.icon}} {{r.label}}{{if r.active " ✓"}}</button>{{/each}}</div>{{/if}}</div>{{/if}}{{/if}}
                <div class="sm-seats sm0428-seats">
                  {{#each this.filteredSeatRows key="number" as |s|}}
                    <button class={{s.css}} type="button" title={{s.label}} aria-label={{s.label}} aria-pressed={{s.selected}} disabled={{this.locked}}
                      {{on "click" (fn this.selectSeat s.number)}}><strong>{{s.number}}</strong>{{#if s.pondLocked}}<small title="Ô đã khóa">🔒</small>{{/if}}{{#if s.eventExcluded}}<small title="Không thi đấu">⊘</small>{{/if}}{{#if s.rankRow}}<small>{{#if s.rankRow.medal}}{{s.rankRow.medal}} · {{/if}}{{s.rankRow.metric}}</small>{{else}}{{#if s.time}}<small>{{s.time}}</small>{{/if}}{{/if}}</button>
                  {{else}}<p class="sm0428-empty">Không có ô phù hợp.</p>{{/each}}
                </div>
              {{#if this.rankVisible}}<section class="sm430-results"><h3>Xếp hạng · {{this.rankEvent.title}}</h3>{{#each this.rankShown key="key" as |r|}}<button type="button" class="btn sm430-result" {{on "click" (fn this.selectSeat r.seat)}}><strong>{{#if r.medal}}{{r.medal}} · {{/if}}Ô {{r.seat}}</strong><span>{{r.name}} {{r.session}}</span><b>{{r.metric}}</b></button>{{else}}<p>Chưa có kết quả hoặc đang tải.</p>{{/each}}<button type="button" class="btn" {{on "click" this.toggleRankAll}}>{{if this.rankAll "Thu gọn" "Xem tất cả"}}</button></section>{{/if}}
              {{#if this.showOverview}}<div class="sm-panel sm-fish-overview-v046 sm048-log"><h3><button class="btn sm-btn-teal sm-full" type="button" aria-expanded={{this.fishLogOpen}} {{on "click" this.showFishLog}}>🐟 Diễn biến cá hôm nay ({{this.fishLogCount}} con) {{if this.fishLogOpen "▴" "▾"}}</button></h3>{{#if this.fishLogOpen}}
                <div class="sm0417-log-filters"><label>Ngày<input type="date" value={{this.fishLogDate}} {{on "change" (fn this.setFishLogFilter "fishLogDay")}} /></label><label>Số ô<input type="number" min="1" max="500" placeholder="Tất cả" value={{this.fishLogSeat}} {{on "change" (fn this.setFishLogFilter "fishLogSeat")}} /></label><label>Trọng lượng<select {{on "change" (fn this.setFishLogFilter "fishLogWeighed")}} value={{this.fishLogWeighed}}><option value="">Tất cả</option><option value="yes">Đã cân</option><option value="no">Chưa cân</option></select></label><button type="button" class="btn sm-btn-blue" {{on "click" this.resetFishLogFilters}}>↻ Hôm nay</button></div>
                <small>{{this.fishLogTitle}} · Báo cá trong hồ &amp; giải đấu</small>
                {{#if this.fishLogLoading}}<p role="status">Đang tải lịch sử…</p>{{else if this.fishLogError}}<p role="alert" class="sm-error">{{this.fishLogError}}</p><button type="button" class="btn" {{on "click" this.retryCatchLog}}>Thử lại</button>{{else}}
                <div class="sm-report-grid sm0417-log-summary">{{#each this.fishLogMetrics key="label" as |r|}}<div class="sm-tone-teal"><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                <div class="sm048-fish-tiles">{{#each this.fishLogTiles key="value" as |t|}}<button type="button" class="btn {{t.tone}} {{if t.active 'sm048-selected'}}" aria-pressed={{t.active}} {{on "click" (fn this.chooseLogFish t.value)}}><small>{{t.name}}</small><strong>{{t.quantity}} con</strong></button>{{/each}}</div>
                {{#each this.fishLogRows key="id" as |r|}}<div class="sm048-log-row {{r.tone}}"><button type="button" class="btn sm048-log-seat" disabled={{this.locked}} {{on "click" (fn this.openLogSeat r)}}><strong>Ô {{r.seat}}</strong>{{#if r.session_ca}}<small>{{r.session_ca}}</small>{{/if}}<small>{{r.time}}</small></button><div class="sm048-log-text"><strong>🐟 {{r.name}} · {{r.quantity}} con</strong>{{#if r.guest}}<small>👤 {{r.guest}}</small>{{/if}}{{#if r.note}}<small>{{r.note}}</small>{{/if}}{{#if r.journalLink}}<a href={{r.journalLink}}>🏆 {{r.tournamentName}}</a>{{else}}{{#if r.tournamentName}}<small>🏆 {{r.tournamentName}}</small>{{/if}}{{/if}}</div><div class="sm420-log-meta"><strong>{{r.label}}</strong><small>{{r.status}}</small></div><div class="sm420-log-actions">{{#if r.images.length}}<div class="sm420-log-photos">{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer" aria-label="Xem ảnh báo cá"><img src={{img.url}} alt="Ảnh báo cá" loading="lazy" /></a>{{/each}}</div>{{/if}}{{#if this.canEditFishLog}}{{#if r.editable}}<button class="btn sm-btn-blue btn-small" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "edit_catch" r)}}>✎ Sửa</button>{{/if}}{{/if}}</div></div>{{else}}<small>Chưa có báo cá phù hợp.</small>{{/each}}
                {{#if this.fishLogDisplayMore}}<button type="button" class="btn sm-btn-blue sm-full" {{on "click" this.toggleFishLogAll}}>Xem thêm</button>{{/if}}{{#if this.fishLogAll}}<div class="sm-pager">{{#if this.fishLogPrev}}<button type="button" class="btn" {{on "click" (fn this.fishLogPageStep -1)}}>Trước</button>{{/if}}<span>Trang {{this.fishLogPage}}</span>{{#if this.fishLogMore}}<button type="button" class="btn" {{on "click" (fn this.fishLogPageStep 1)}}>Sau</button>{{/if}}<button type="button" class="btn" {{on "click" this.toggleFishLogAll}}>Thu gọn</button></div>{{/if}}
                {{/if}}{{/if}}</div>{{/if}}
              <details class="sm-calendar"><summary>▦ Lịch đặt ô ({{this.bookingCount}})</summary><label>Lọc theo ngày <input type="date" value={{this.bookingDay}} {{on "input" this.filterBooking}} /></label>{{#each this.calendarRows key="id" as |b|}}<div class="sm-row"><div><strong>Ô {{b.seat}} · {{b.guest_name}}</strong><small>{{b.when}} · {{b.guest_phone}} · Cọc {{b.depositLabel}}</small><small>{{b.note}}</small></div><button type="button" class="btn btn-primary" disabled={{if b.occupied true this.locked}} {{on "click" (fn this.calendarAction "receive" b)}}>Nhận ô</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.calendarAction "move_booking" b)}}>Đổi</button><button type="button" class="btn sm-btn-red" {{on "click" (fn this.calendarAction "cancel_booking" b)}}>Hủy</button></div>{{else}}<p>Chưa có lịch đặt phù hợp.</p>{{/each}}</details>
              </section>
              {{/unless}}
              {{#unless this.embedded}}{{#if this.mobileSeatVisible}}<button class="sm0428-drawer-shade" type="button" aria-label="Đóng bảng ô" {{on "click" this.closeMobileSeat}}></button>{{/if}}{{/unless}}
              <section class="sm-panel sm-seat-detail sm-operation-v046" data-mobile-open={{this.mobileSeatVisible}} {{on "keydown" this.seatDrawerKey}}>
                <div class="sm-title"><h2>▦ Ô {{this.selected}}{{#if this.visit.session_ca}} · {{this.visit.session_ca}}{{/if}}</h2><span>{{this.current.label}}</span>{{#unless this.embedded}}<button type="button" class="btn sm0428-drawer-close" aria-label="Đóng bảng ô" {{on "click" this.closeMobileSeat}}>×</button>{{/unless}}</div>
                {{#if this.selectedPondLocked}}<button type="button" class="btn sm-btn-green sm-full" disabled={{this.locked}} {{on "click" (fn this.unlockSeat "pond")}}>🔓 Mở khóa ô {{this.selected}}</button>{{/if}}{{#if this.selectedEventExcluded}}<button type="button" class="btn sm-btn-blue sm-full" disabled={{this.locked}} {{on "click" (fn this.unlockSeat "event")}}>🏆 Cho phép ô {{this.selected}} tham gia giải</button>{{/if}}
                {{#if this.visit}}
                  {{#if this.competitionSummary}}<div class="sm-competition-summary"><strong>🏆 Thông tin thi đấu</strong>{{#if this.competitionSummary.countLabel}}<span>{{this.competitionSummary.countLabel}} trong giải</span>{{/if}}{{#each this.competitionSummary.fishSummary key="species" as |f|}}<small>{{f.species}} · {{f.label}}</small>{{/each}}{{#each this.competitionSummary.awardLabels key="key" as |a|}}<small class="sm-competition-award">🏆 {{a.title}} · {{a.status}}</small>{{/each}}</div>{{/if}}
                  {{#unless this.currentProgramVisit}}<div class="sm-alert">Lượt đang liên kết chương trình khác. Không ghi cá hoặc thay đổi liên kết tại đây.</div>{{/unless}}
                  {{#if this.visitGiftRows.length}}<div class="sm-competition-summary"><strong>🎁 Quà của lượt câu</strong>{{#each this.visitGiftRows key="@identity" as |gift|}}<small>{{gift.title}} · {{gift.reward}}: {{gift.total}} phần · Chờ {{gift.pending}} · Đã trao {{gift.delivered}}</small>{{/each}}</div>{{/if}}{{#if this.visit.tournament_active}}{{#if this.currentProgramVisit}}{{#if this.giftConsoleComponent}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openGiftConsole this.visit.tournament_id this.visit.id)}}>🎁 Quản lý quà giải đấu</button>{{/if}}{{/if}}{{/if}}
                  <div class="sm-person sm-row"><div><strong>{{if this.visit.guest_name this.visit.guest_name "Khách lẻ"}}</strong><small>{{this.visitPhone}}</small></div><button type="button" class="btn btn-small sm-btn-gray" disabled={{this.locked}} {{on "click" (fn this.openForm "edit_guest" null)}}>✎ Sửa</button></div>
                  <div class="sm-three"><div class="sm-info-blue"><small>◷ Giờ nhận</small><b>{{this.visitStart}}</b></div><div class="sm-info-amber"><small>◴ Hết ca</small><b>{{this.visitEnd}}</b></div><div class="sm-info-teal"><small>🐟 Cá đã lên</small><b>{{this.visit.fish_count}} con</b></div></div>
                  <div class="sm-actions sm-icons">{{#if this.visit.tournament_active}}{{#unless this.embedded}}{{#if this.currentProgramVisit}}<button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" this.openFinalWeight}}>⚖ Cân cá cuối giải</button>{{/if}}{{/unless}}{{/if}}
                    {{#if this.customQuick}}{{#each this.quickActions key="id" as |q|}}<button type="button" class="btn {{q.tone}}" disabled={{q.disabled}} {{on "click" (fn this.runQuick q.id)}}><span aria-hidden="true">{{q.icon}}</span> {{q.label}}</button>{{/each}}{{else}}
                    <button type="button" class="btn sm-btn-blue" disabled={{if this.currentProgramVisit this.locked true}} {{on "click" this.openCatch}}>🐟 Báo cá</button>
                    
                    <button type="button" class="btn sm-btn-amber" disabled={{unless this.orderReady true this.locked}} {{on "click" (fn this.openForm "add_services" null)}}>🛒 Dịch vụ</button>
                    <button type="button" class="btn sm-btn-purple" disabled={{unless this.receiveReady true this.locked}} {{on "click" (fn this.openForm "extend" null)}}>◷ Nối ca</button>
                    <button type="button" class="btn sm-btn-purple" disabled={{unless this.canMoveVisit true (unless this.moveChoices.length true this.locked)}} {{on "click" (fn this.openForm "move" null)}}>⇄ Đổi ô</button>
                    <button type="button" class="btn sm-btn-gray" disabled={{this.locked}} {{on "click" (fn this.openForm "edit_session" null)}}>✎ Sửa giờ</button>
                    <button type="button" class="btn sm-btn-green" disabled={{unless this.hasBalance true this.locked}} {{on "click" (fn this.openForm "pay" null)}}>▣ Thanh toán</button>
                    <button type="button" class="btn sm-btn-amber" disabled={{this.locked}} {{on "click" (fn this.openForm "release" null)}}>↪ Trả ô</button>
                    <button type="button" class="btn sm-btn-teal" disabled={{this.locked}} {{on "click" (fn this.openFish "buy" true)}}>Thu mua cá</button><button type="button" class="btn sm-btn-teal" disabled={{this.locked}} {{on "click" (fn this.openFish "sell" true)}}>Bán lẻ cá</button>
                    <button type="button" class="btn sm-btn-blue" {{on "click" this.toggleHistory}}>☷ Lịch sử</button>{{#unless this.embedded}}<button type="button" class="btn sm-btn-purple" disabled={{this.locked}} {{on "click" (fn this.openForm "grant_visit_reward" null)}}>🎁 Tặng Rung / Quà</button>{{/unless}}
                    {{/if}}
                  </div>
                  {{#if this.canLink}}<button type="button" class="btn sm-full sm-btn-purple" disabled={{this.locked}} {{on "click" (fn this.openForm "link_tournament" null)}}>Liên kết giải đang câu</button>{{/if}}
                  <div class="sm-bill sm-bill-v040">
                    <button type="button" class="btn sm-full sm-bill-toggle" aria-expanded={{this.billOpen}} {{on "click" this.toggleBill}}>▤ Chi tiết hóa đơn {{if this.billOpen "▴" "▾"}}</button>
                    {{#if this.billOpen}}
                      <h4>◷ Tiền ca câu</h4>
                      {{#each this.fishingLines key="id" as |l|}}<div class="sm-row {{if l.voided_at 'sm-void'}}"><div><strong>{{l.name}}</strong><small>{{l.quantity}} × {{l.unitLabel}} / {{l.unit}}</small></div><b>{{l.total}}</b></div>{{/each}}
                      <h4>🛒 Dịch vụ phát sinh</h4>
                      {{#each this.serviceLines key="id" as |l|}}<div class="sm-row {{if l.voided_at 'sm-void'}}"><div><strong>{{l.name}}</strong><small>{{l.quantity}} × {{l.unitLabel}} / {{l.unit}}{{#if l.voided_at}} · Đã hủy: {{l.void_reason}}{{/if}}</small></div><b>{{l.total}}</b>{{#if l.canVoid}}<button type="button" class="btn btn-small sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "void_line" l)}}>Hủy</button>{{/if}}</div>{{else}}<small>Chưa phát sinh dịch vụ.</small>{{/each}}
                      <div class="sm-row"><span>Tổng dịch vụ</span><b>{{this.service}}</b></div>
                      {{#if this.fishSaleLines.length}}<h4>🐟 Bán lẻ cá</h4>{{#each this.fishSaleLines key="id" as |l|}}<div class="sm-row"><span>{{l.name}}</span><b>{{l.total}}</b></div>{{/each}}{{/if}}
                    {{/if}}
                    {{#if this.visitRewardRows.length}}<div class="sm048-reward-invoice"><h4>🎁 Rung / Quà / Lật vợt / Khuyên</h4>{{#each this.visitRewardRows key="id" as |r|}}<div class="sm-row"><div><strong>{{r.name}}</strong><small>{{r.time}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}{{#if r.gift}}<small>Quà hiện vật</small>{{else if r.claim_id}}<small>{{r.gift_name}} · Còn phải trả {{r.balanceLabel}}</small>{{else}}<small>Cấn {{r.creditLabel}} · Thực trả {{r.paidLabel}}</small>{{/if}}</div>{{#if r.canSettle}}<button type="button" class="btn sm-btn-purple" disabled={{this.locked}} {{on "click" (fn this.payVisitReward r)}}>Trao / trả</button>{{else}}{{#unless r.claim_id}}{{#unless r.gift}}<b>{{r.amountLabel}}</b>{{/unless}}{{/unless}}{{/if}}</div>{{/each}}</div>{{/if}}
                    <div class="sm-fin-summary sm0410-fin-summary">
                      <div class="sm-row sm-fin-total"><span>Tổng hóa đơn</span><b>{{this.selectedTotal}}</b></div>
                      <div class="sm-row sm-fin-paid"><span>Đã thu · {{this.paymentState}}</span><b>{{this.paidLabel}}</b></div>
                      <div class="sm-row sm-fin-credit"><span>Cấn trừ thưởng</span><b>{{this.awardCreditLabel}}</b></div>
                      {{#if this.visit.deposit_credit}}<div class="sm-row sm-fin-credit"><span>Cọc đã thu</span><b>{{this.depositLabel}}</b></div>{{/if}}{{#if this.visit.fish_credit}}<div class="sm-row sm-fin-credit"><span>Cấn tiền mua cá</span><b>{{this.fishCreditLabel}}</b></div>{{/if}}{{#if this.visit.debt_waiver}}<div class="sm-row sm-fin-credit"><span>Điều chỉnh nợ</span><b>{{this.waiverLabel}}</b></div>{{/if}}
                      {{#if this.visit.tournament_id}}<button type="button" class="btn sm-full sm-btn-purple" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" this.visit)}}>Chi thưởng / cấn trừ</button>{{/if}}
                      {{#if this.activeRewardMetrics.length}}<div class="sm-report-grid">{{#each this.activeRewardMetrics key="label" as |r|}}<div class="sm-tone-purple"><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>{{/if}}
                      <div class="sm-total {{if this.hasBalance "sm-due" "sm-settled"}}"><span>Còn phải thu</span><strong>{{this.balanceLabel}}</strong></div>{{#if this.visitRewardDue}}<div class="sm-total sm-due"><span>Hồ phải trả khách</span><strong>{{this.visitRewardDueLabel}}</strong></div>{{/if}}
                    </div>
                    <div class="sm0410-end-grid">{{#if this.hasBalance}}<button type="button" class="btn btn-primary sm-full sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" null)}}>▣ {{if this.embedded "Khách thanh toán (giữ ô)" "Thanh toán giữ ô"}}</button>{{/if}}
                    <div class="sm-end-actions"><h4>↪ Thao tác kết thúc lượt</h4><button type="button" class="btn btn-primary sm-full sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "checkout" null)}}>✓ Thanh toán &amp; trả ô</button><button type="button" class="btn sm-full sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "cancel_visit" null)}}>✕ Hủy lượt chưa thu</button>{{#if this.hasBalance}}<button type="button" class="btn sm-full sm-btn-amber" disabled={{this.locked}} {{on "click" (fn this.openForm "release_unpaid" null)}}>↪ Trả ô chưa thanh toán</button>{{/if}}</div></div>
                  </div>
                {{else}}
                  {{#unless this.booking}}{{#each this.seatCalendarRows key="id" as |b|}}<div class="sm-row"><div><strong>{{b.guest_name}}</strong><small>{{b.when}} · Cọc {{b.depositLabel}}</small></div><button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.calendarAction "receive" b)}}>Nhận đặt trước</button></div>{{/each}}{{/unless}}
                  {{#if this.booking}}<p><strong>{{this.booking.guest_name}}</strong> · {{this.bookingTime}}</p><p>{{this.booking.note}}</p>{{/if}}
                  {{#if this.receiveBlockReason}}<p class="sm-alert" role="status">{{this.receiveBlockReason}}</p>{{/if}}
                  {{#if this.receiveReady}}
                    <button type="button" class="btn btn-primary sm-full sm-btn-green" disabled={{unless this.receiveHere true this.locked}} {{on "click" (fn this.openForm "receive" null)}}>{{if this.booking "Khách đến – nhận ô" (if this.embedded "Nhận ô" "＋ Nhận ô")}}</button>
                  {{else}}<p>Chưa có ca câu đang bán. Vào Thiết lập để tạo giá ca.</p>{{/if}}
                  {{#if this.booking}}
                    {{#if this.moveChoices.length}}<button type="button" class="btn sm-full sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "move_booking" null)}}>Đổi ô đặt</button>{{/if}}<button type="button" class="btn sm-full sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "cancel_booking" null)}}>Hủy đặt ô</button>
                  {{else}}{{#if this.embedded}}{{#if this.showBookingAdd}}<button type="button" class="btn sm-full sm-btn-blue" disabled={{unless this.receiveHere true this.locked}} {{on "click" (fn this.openForm "book_calendar" null)}}>Đặt trước theo lịch</button>{{/if}}<button type="button" class="btn sm-full sm-btn-blue" disabled={{unless this.receiveHere true this.locked}} {{on "click" (fn this.openForm "book" null)}}>Giữ ô nhanh (không cọc)</button>{{else}}<div class="sm049-empty-actions">{{#if this.showBookingAdd}}<button type="button" class="btn sm-full sm-btn-blue" disabled={{unless this.bookReady true this.locked}} {{on "click" (fn this.openForm "book_calendar" null)}}>📅 Đặt trước theo lịch</button><button type="button" class="btn sm-full sm-btn-amber" disabled={{unless this.bookReady true this.locked}} {{on "click" (fn this.openForm "book" null)}}>🔖 Giữ ô nhanh (không cọc)</button>{{/if}}</div>{{/if}}{{/if}}<button type="button" class="btn sm-btn-gray sm-full" {{on "click" this.toggleHistory}}>☷ Lịch sử ô</button>
                {{/if}}
              </section>
            </div>
            {{#if this.historyOpen}}                      <div class="sm-modal-backdrop" aria-hidden="true"></div>
                      <section class="sm-panel sm-history-dialog" role="dialog" aria-modal="true" aria-label="Lịch sử lượt câu" {{on "keydown" this.historyKeyDown}}>
                        <div class="sm-title"><h2>Lịch sử · Ô {{this.historySeat}}</h2><button type="button" class="btn sm-history-close" {{on "click" this.closeVisitHistory}}>Đóng</button></div>
                        <div class="sm-toolbar">{{#if this.visit}}<button type="button" class="btn sm-btn-blue" {{on "click" (fn this.historyMode "current")}}>Lượt hiện tại</button>{{/if}}<button type="button" class="btn sm-btn-teal" {{on "click" (fn this.historyMode "all")}}>Toàn bộ lịch sử ô</button></div>{{#if this.historyIsAll}}<div class="sm-toolbar"><label>Từ ngày<input type="date" value={{this.seatHistoryFrom}} {{on "input" (fn this.seatHistoryDate "seatHistoryFrom")}} /></label><label>Đến ngày<input type="date" value={{this.seatHistoryTo}} {{on "input" (fn this.seatHistoryDate "seatHistoryTo")}} /></label><button type="button" class="btn sm-btn-blue" {{on "click" this.seatHistoryFilter}}>Lọc</button></div>{{#each this.historySeatRowsPreview.rows key="id" as |v|}}<button type="button" class="btn sm047-log sm-tone-blue sm024-history-visit" {{on "click" (fn this.historyChoose v.id)}}><span><strong>Ô {{v.seat}} {{v.session_ca}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>Nhận {{v.startLabel}} · Hết ca {{v.endLabel}}</small><small>{{v.closedLabel}} · {{v.statusLabel}} · {{v.fish_count}} cá</small></span><span><b>{{v.totalLabel}}</b><small>Còn {{v.dueLabel}}</small></span></button>{{else}}<p>Chưa có lượt câu.</p>{{/each}}{{#if this.historySeatRowsPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.historySeatRowsPreview.expanded}} {{on "click" (fn this.toggleCompact "historySeatRows")}}>{{if this.historySeatRowsPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}<div class="sm-toolbar">{{#if this.historySeatPrev}}<button type="button" class="btn" {{on "click" (fn this.historySeatPage -1)}}>Trước</button>{{/if}}{{#if this.historySeatNext}}<button type="button" class="btn" {{on "click" (fn this.historySeatPage 1)}}>Sau</button>{{/if}}</div>{{/if}}{{#if this.visitHistory.visit}}<p>Chi tiết lượt #{{this.visitHistory.visit.id}} · {{this.visitHistory.visit.guest_name}} · {{this.visitHistory.visit.fish_count}} cá</p> <div class="sm024-history-summary">{{#each this.historyTimeMetrics as |m|}}<span><small>{{m.label}}</small><strong>{{m.value}}</strong></span>{{/each}}</div>{{/if}}
                        <div class="sm-toolbar">{{#each this.visitHistoryFilters key="id" as |f|}}<button type="button" class="btn sm-bill-filter-v0421" data-tone={{f.tone}} aria-pressed={{f.selected}} {{on "click" (fn this.filterVisitHistory f.id)}}>{{f.label}}</button>{{/each}}</div>
                        {{#if this.visitHistoryLoading}}<p role="status">Đang tải lịch sử…</p>{{else if this.visitHistoryError}}<p class="sm-error" role="alert">{{this.visitHistoryError}}</p><button type="button" class="btn sm-btn-blue" {{on "click" this.retryVisitHistory}}>Thử lại</button>
                        {{else if this.visitHistory}}
                          <div class="sm-report-grid">{{#each this.visitRewardMetrics key="label" as |r|}}<div class="sm-tone-purple"><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                          {{#each this.visitHistoryRowsPreview.rows key="id" as |r|}}<div class="sm-row sm-history-entry {{r.tone}} {{if r.voided "sm-void"}}"><div><strong>{{r.icon}} {{r.title}}{{if r.voided " · Đã hủy"}}</strong><small>{{r.time}} · {{r.actorLabel}}</small>{{#if r.detail}}<small>{{r.detail}}</small>{{/if}}{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Xem ảnh</a>{{/each}}{{#if r.methodLabel}}<small>{{r.methodLabel}}</small>{{/if}}</div>{{#if r.amountLabel}}<b>{{r.amountLabel}}</b>{{/if}}</div>{{else}}<p>Chưa có lịch sử phù hợp.</p>{{/each}}{{#if this.visitHistoryRowsPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.visitHistoryRowsPreview.expanded}} {{on "click" (fn this.toggleCompact "visitHistoryRows")}}>{{if this.visitHistoryRowsPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                          <div class="sm-pager">{{#if this.visitHistoryPrev}}<button type="button" class="btn" {{on "click" (fn this.pageVisitHistory -1)}}>Trước</button>{{/if}}<span>Trang {{this.visitHistory.page}} · {{this.visitHistory.total}} thao tác</span>{{#if this.visitHistoryNext}}<button type="button" class="btn" {{on "click" (fn this.pageVisitHistory 1)}}>Sau</button>{{/if}}</div>
                        {{/if}}
                        {{#unless this.historyIsAll}}{{#if this.visibleCatches.length}}<details><summary>Quản lý cá đã báo</summary>{{#each this.visibleCatches key="id" as |r|}}<div class="sm-row {{if r.voided_at "sm-void"}}"><span>{{r.label}} {{r.species}}</span>{{#unless r.voided_at}}<button type="button" class="btn sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.historyVoidCatch r)}}>Hủy</button>{{/unless}}</div>{{/each}}</details>{{/if}}{{/unless}}
                      </section>{{/if}}
              {{#unless this.embedded}}<section class="sm-panel sm-billing sm0410-billing" aria-label="Thanh toán và công nợ">
                <div class="sm-title"><h2>Thanh toán &amp; công nợ</h2><button type="button" class="btn btn-small sm-btn-blue" disabled={{this.locked}} {{on "click" this.billReload}}>Tải lại</button></div>
                {{#if this.billError}}<p class="sm-error" role="alert">{{this.billError}}</p>{{/if}}
                {{#if this.billBoard}}
                  <div class="sm-report-grid">{{#each this.billSummary key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                  <form class="sm-toolbar" {{on "submit" this.billSearch}}><input class="sm-grow" type="search" maxlength="120" aria-label="Tìm hóa đơn" placeholder="Tên khách, số ô, #mã hóa đơn..." value={{this.billQuery}} {{on "input" this.billSearchInput}} /><button type="submit" class="btn sm-btn-blue" disabled={{this.locked}}>Tìm</button></form>
                  <div class="sm-toolbar sm-bill-filters">{{#each this.billFilters key="key" as |f|}}<button type="button" class="btn {{if f.selected "sm-btn-blue"}}" aria-pressed={{f.selected}} disabled={{this.locked}} {{on "click" (fn this.billChangeFilter f.key)}}>{{f.label}}</button>{{/each}}</div>
                  <div class="sm-toolbar"><button type="button" class="btn btn-small sm-btn-blue" disabled={{this.billPayBlocked}} {{on "click" (fn this.billSelect true)}}>Chọn khoản chưa thu trên trang</button><button type="button" class="btn btn-small" disabled={{this.billPayBlocked}} {{on "click" (fn this.billSelect false)}}>Bỏ chọn</button></div>
                  {{#if this.billChosen.length}}<div class="sm-bill-selected sm-tone-blue sm048-sticky"><div><small>Đã chọn {{this.billChosen.length}} hóa đơn</small><strong>{{this.billChosenTotal}}</strong></div><button type="button" class="btn sm-btn-green" disabled={{this.billPayBlocked}} {{on "click" (fn this.openBillPay null)}}>Thanh toán đã chọn</button></div>{{/if}}
                  <small class="sm0410-bill-note">{{this.billPeriodLabel0410}}</small>
                  {{#each this.billGroups0410 key="id" as |g|}}
                  {{#if g.isYesterday}}<button type="button" class="btn sm-full sm0410-disclosure" aria-expanded={{g.visible}} {{on "click" this.toggleBillYesterday0410}}>{{if g.visible "▾" "▸"}} {{g.label}} · {{g.rows.length}} hóa đơn</button>{{else}}<h4 class="sm0410-day">{{g.label}}</h4>{{/if}}
                  {{#if g.visible}}{{#each g.rows key="id" as |v|}}
                    <div class="sm-billing-row {{v.tone}}">
                      <div class="sm-billing-main">
                        <input type="checkbox" aria-label="Chọn hóa đơn #{{v.id}}" checked={{v.checked}} disabled={{if v.canPay this.billPayBlocked true}} {{on "change" (fn this.billCheck v.id)}} />
                        <div class="sm-bill-identity"><strong>Ô {{v.seat}}{{#if v.session_ca}} · {{v.session_ca}}{{/if}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>#{{v.id}} · Vào: {{v.time}}</small>{{#if v.closedTime}}<small>Trả ô: {{v.closedTime}} · {{v.durationText}}</small>{{else if v.expectedEnd}}<small>Hết ca dự kiến: {{v.expectedEnd}}</small>{{/if}}<div class="sm-bill-statuses"><span class="sm-status-chip" data-status={{v.visitTone}}>{{v.stateLabel}}</span><span class="sm-status-chip" data-status={{v.paymentTone}}>{{v.paymentLabel}}</span></div></div>
                        <div class="sm-bill-numbers"><small>Tổng {{v.totalLabel}}</small><small>Đã thu {{v.paidLabel}} · Cấn/giảm {{v.creditLabel}}</small></div>
                        <div class="sm-bill-due"><small>{{if v.canPay "Còn thu" "Đã thu"}}</small><strong>{{if v.canPay v.balanceLabel v.paidLabel}}</strong></div>
                        {{#if v.canPay}}<button type="button" class="btn sm-btn-green" disabled={{this.billPayBlocked}} {{on "click" (fn this.openBillPay v)}}>{{v.actionLabel}}</button>{{/if}}
                        <button type="button" class="btn btn-small sm-btn-blue" aria-expanded={{v.detailOpen}} {{on "click" (fn this.toggleBillDetail v.id)}}>{{if v.detailOpen "Thu gọn" "Chi tiết"}}</button>
                      </div>
                      {{#if v.detailOpen}}<div class="sm-receipt sm-bill-inline"><h4>Chi tiết hóa đơn #{{v.id}}</h4>
                        {{#if this.billDetailLoading}}<p role="status">Đang tải chi tiết…</p>{{else if this.billDetailError}}<p class="sm-error" role="alert">{{this.billDetailError}}</p><button type="button" class="btn sm-btn-blue" {{on "click" this.retryBillDetail}}>Thử lại</button>
                        {{else if this.billDetail}}
                          {{#if this.canAddBillService}}<button type="button" class="btn sm-btn-amber" disabled={{this.locked}} {{on "click" this.openBillService}}>🛒 Thêm dịch vụ vào hóa đơn</button>{{/if}}
                          {{#each this.billDetailGroups key="kind" as |g|}}<h4>{{g.label}}</h4>{{#each g.rows key="id" as |l|}}<div class="sm-row {{if l.voided_at "sm-void"}}"><div><strong>{{l.name}}</strong><small>{{l.quantity}} × {{l.unitLabel}} / {{l.unit}}{{#if l.voided_at}} · Đã hủy: {{l.void_reason}}{{/if}}</small></div><b>{{l.total}}</b></div>{{/each}}{{/each}}
                          <h4>Rung / Quà &amp; thưởng</h4>{{#each this.billDetail.visit.program_gifts key="@identity" as |gift|}}<div class="sm-row"><div><strong>🎁 {{gift.reward}}</strong><small>{{gift.title}} · Chờ {{gift.pending}} · Đã trao {{gift.delivered}}</small></div></div>{{/each}}{{#if this.billDetail.visit.program_gifts.length}}{{#if this.giftConsoleComponent}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openGiftConsole this.billDetail.visit.tournament_id this.billDetail.visit.id)}}>Quản lý quà lượt này</button>{{/if}}{{/if}}<div class="sm-report-grid">{{#each this.billRewardMetrics key="label" as |r|}}<div class="sm-tone-purple"><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                          {{#each this.billRewardRows key="id" as |r|}}<div class="sm-row {{if r.voided "sm-void"}}"><div><strong>{{r.name}}</strong><small>{{r.time}} · {{if r.gift "Quà hiện vật" r.methodLabel}}{{if r.voided " · Đã hủy"}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}{{#unless r.gift}}{{#if r.pending}}<small>Hồ phải trả khách · {{r.gift_name}}</small>{{else}}<small>Cấn {{r.offsetLabel}} · Trả {{r.cashLabel}}</small>{{/if}}{{/unless}}{{#if r.note}}<small>{{r.note}}</small>{{/if}}</div>{{#unless r.gift}}<b>{{r.amountLabel}}</b>{{/unless}}{{#if r.canSettle}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.payVisitReward r)}}>Trao / trả</button>{{/if}}</div>{{else}}<small>Chưa có Rung / Quà.</small>{{/each}}
                          <h4>Lịch sử thực thu ({{this.billDetail.payment_count}})</h4>{{#each this.billPaymentRows key="id" as |r|}}<div class="sm-row"><div><strong>{{r.time}} · {{r.actorLabel}} · {{r.methodLabel}}</strong><small>{{r.note}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}</div><b>{{r.amountLabel}}</b></div>{{else}}<p>Chưa ghi nhận thu tiền.</p>{{/each}}
                          <div class="sm-pager">{{#if this.billHistoryPrev}}<button type="button" class="btn" {{on "click" (fn this.billHistoryPage -1)}}>Trước</button>{{/if}}<span>Trang {{this.billDetail.page}}</span>{{#if this.billHistoryNext}}<button type="button" class="btn" {{on "click" (fn this.billHistoryPage 1)}}>Sau</button>{{/if}}</div>
                          <div class="sm-report-grid">{{#each this.billDetailSummary key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div>
                        {{/if}}
                      </div>{{/if}}
                    </div>
                  {{/each}}{{/if}}{{else}}<p>Không có hóa đơn phù hợp.</p>{{/each}}
                  <div class="sm-pager">{{#if this.billPrev}}<button type="button" class="btn" disabled={{this.billLoading}} {{on "click" (fn this.billPage -1)}}>Trước</button>{{/if}}<span>Trang {{this.billBoard.page}} · {{this.billBoard.total}} hóa đơn</span>{{#if this.billNext}}<button type="button" class="btn" disabled={{this.billLoading}} {{on "click" (fn this.billPage 1)}}>Sau</button>{{/if}}</div>

                {{else}}{{#if this.billLoading}}<p>Đang tải hóa đơn…</p>{{/if}}{{/if}}
              </section>
            {{/unless}}
          {{else if this.showServices}}
            <section class="sm-panel sm-service-v046"><div class="sm-title"><h2>🛒 Bảng giá dịch vụ riêng</h2></div>
              <div class="sm-toolbar"><button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "save_category" null)}}>+ Thêm nhóm mới</button>
                {{#if this.data.categories.length}}<button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "save_product" null)}}>+ Thêm dịch vụ mới</button>{{/if}}
                <input class="sm-grow" placeholder="Tìm dịch vụ" aria-label="Tìm dịch vụ" value={{this.query}} {{on "input" this.searchProducts}} />
              </div>
              {{#each this.catalog key="id" as |c|}}
                <div class="sm-section-title sm-catalog-heading {{c.tone}}"><strong><span aria-hidden="true">{{c.icon}}</span> {{c.name}} <small>({{c.count}} dịch vụ)</small> {{unless c.active "· Ngừng bán"}}</strong><div class="sm-toolbar"><button type="button" class="btn btn-small sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.addProductToGroup c)}}>+ Thêm dịch vụ</button><button type="button" class="btn btn-small sm-btn-gray" disabled={{this.locked}} {{on "click" (fn this.openForm "save_category" c)}}>✎ Sửa tên nhóm</button></div></div>
                {{#each c.products key="id" as |p|}}<div class="sm-row"><div><strong><span aria-hidden="true">{{p.icon}}</span> {{p.name}}</strong><small>{{p.unit}} {{unless p.active "· Ngừng bán"}}</small></div><b class="sm-catalog-price">{{p.priceLabel}}</b><button type="button" class="btn btn-small sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "save_product" p)}}>✎ Sửa</button></div>{{else}}<p class="sm-muted">Chưa có dịch vụ phù hợp.</p>{{/each}}
              {{else}}<p>Tạo nhóm đầu tiên (ví dụ Nước uống, Đồ ăn, Mồi câu), rồi thêm sản phẩm và đơn giá.</p>{{/each}}
            </section>
          {{else if this.showCustomers}}
            <section class="sm-panel sm-customer-panel">
              <div class="sm-title"><h2>Khách quen / thân thiết</h2><button type="button" class="btn btn-primary sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "save_customer" null)}}>+ Khách</button></div>
              {{#if this.history}}<div class="sm-receipt"><div class="sm-title"><h3>Lịch sử · {{this.history.customer.name}}</h3><button type="button" class="btn btn-small" {{on "click" this.closeHistory}}>Đóng</button></div>
                {{#each this.historyRows key="id" as |v|}}<div class="sm-row"><div><strong>Ô {{v.seat}}{{#if v.session_ca}} · {{v.session_ca}}{{/if}} · {{v.statusLabel}}</strong><small>{{v.time}}</small></div><b>{{v.amountLabel}}</b></div>{{else}}<p>Chưa có lượt câu.</p>{{/each}}
                <details><summary>Lịch sử điều chỉnh / thu nợ</summary>{{#each this.historyManual key="id" as |r|}}<div class="sm-row"><div><strong>{{r.reason}}</strong><small>{{r.time}} · Gốc {{r.amountLabel}} · Thu {{r.paidLabel}} · Giảm {{r.waivedLabel}}</small></div><b>{{r.balanceLabel}}</b></div>{{/each}}{{#each this.historyDebtEvents key="id" as |r|}}<div class="sm-row"><div><strong>{{r.label}}</strong><small>{{r.time}} · ID {{r.actor_id}}</small><small class="sm-audit-detail">{{r.detail}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Xem ảnh chứng từ</a>{{/each}}</div></div>{{/each}}</details><div class="sm-pager">{{#if this.historyPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.pageHistory -1)}}>Trước</button>{{/if}}<span>Trang {{this.history.page}} · {{this.history.total}} lượt</span>{{#if this.historyNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.pageHistory 1)}}>Sau</button>{{/if}}</div></div>{{/if}}
              <div class="sm-total"><span>Tổng công nợ đã trả ô</span><strong class="sm-debt-number">{{this.oldDebtLabel}}</strong></div><label class="sm-check"><input type="checkbox" checked={{this.debtOnly}} {{on "change" this.toggleDebts}} /> Chỉ khách còn nợ</label>
              <input placeholder="Tìm tên, điện thoại, nhóm" aria-label="Tìm khách" value={{this.customerQuery}} {{on "input" this.searchCustomers}} />
              <label><input type="checkbox" checked={{this.showArchivedCustomers}} {{on "change" this.toggleArchivedCustomers}} /> Hiện cả khách đã lưu trữ</label>{{#each this.customers key="id" as |c|}}<div class="sm-row sm-customer sm-customer-v046"><div class="sm-customer-info"><strong>{{#if c.avatar}}<img class="sm047-avatar" src={{c.avatar}} alt="" />{{else}}👤{{/if}} {{c.name}}</strong><small>{{c.phone}} {{#if c.tier}}<span class="sm-tier">{{c.tier}}</span>{{/if}} {{unless c.active "· Ngừng sử dụng"}}</small><small><span class="sm-visit-number">{{c.visits}} lượt đã thanh toán</span> · <span class="sm-paid-number">{{c.spentLabel}}</span> · Lần cuối: {{c.lastLabel}}</small><p>{{c.note}}</p>{{#if c.hasDebt}}<strong class="sm-due">Còn nợ {{c.debtLabel}}</strong>{{/if}}</div><div class="sm-customer-actions {{if c.hasDebt "sm-has-debt"}}">{{#if c.hasDebt}}<button type="button" class="btn btn-primary sm-btn-green" {{on "click" (fn this.openForm "customer_debt_pay" c)}}>▣ Thu nợ</button>{{/if}}<button type="button" class="btn btn-small sm-btn-amber" {{on "click" (fn this.openForm "customer_debt_adjust" c)}}>✎ Chỉnh nợ</button><button type="button" class="btn btn-small sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openHistory c.id 1)}}>☷ Lịch sử</button><button type="button" class="btn btn-small sm-btn-gray" disabled={{this.locked}} {{on "click" (fn this.openForm "save_customer" c)}}>✎ Sửa</button>{{#if this.isOwner}}<button type="button" class="btn btn-small sm-btn-red" {{on "click" (fn this.deleteCustomer c)}}>⌫ Xóa / lưu trữ</button>{{/if}}</div></div>{{else}}<p>Chưa có khách phù hợp. Thêm khách quen để chọn khi nhận hoặc đặt ô; khách lẻ không cần nhập tên.</p>{{/each}}
            </section>
          {{else if this.showReports}}
            <section class="sm-panel sm-report-panel sm049-report"><div class="sm-title"><h2>💵 Thu chi theo ngày</h2><button class="btn sm-btn-green" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "add_income" null)}}>+ Ghi thu khác</button><button type="button" class="btn btn-primary sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" null)}}>+ Ghi chi hôm nay</button></div>
              {{#if this.debts.length}}<h3>Công nợ đã trả ô ({{this.data.debt_count}})</h3>{{#each this.debts key="id" as |v|}}<div class="sm-row"><div><strong>#{{v.id}} · Ô {{v.seat}}{{#if v.session_ca}} · {{v.session_ca}}{{/if}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>{{v.time}}</small></div><b>{{v.balanceLabel}}</b><button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" v)}}>Thu nợ</button></div>{{/each}}{{/if}}
              <div class="sm-toolbar"><input type="date" aria-label="Ngày báo cáo" value={{this.day}} {{on "input" this.changeDay}} /><button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" this.loadReport}}>Xem báo cáo</button></div>
              {{#if this.report}}
                <p class="sm-muted">Ngày {{this.report.summary.date}} · giờ Việt Nam · cấn trừ phi tiền không thuộc dòng tiền; thu trừ chi không phải lợi nhuận kế toán.</p>
                {{#each this.reportPrimary key="label" as |g|}}<div class="sm049-metric-group"><h3>{{g.label}}</h3><div class="sm-report-grid">{{#each g.rows key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div></div>{{/each}}<details class="sm024-details"><summary>Chi tiết thu chi</summary>{{#each this.reportSecondary key="label" as |g|}}<div class="sm049-metric-group"><h3>{{g.label}}</h3><div class="sm-report-grid">{{#each g.rows key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div></div>{{/each}}</details>
                <div class="sm-toolbar sm049-filter"><label>Nhóm giao dịch<select value={{this.reportKind049}} {{on "change" this.reportKindChange}}><option value="all">Tất cả</option><option value="income">Khoản thu</option><option value="expense">Khoản chi</option><option value="receipt">Hóa đơn</option></select></label><label>Tìm trong trang đang tải<input type="search" value={{this.reportQuery049}} placeholder="Tên, mã, ô, người ghi" {{on "input" this.reportQueryChange}} /></label></div><small class="sm-muted">Bộ lọc chỉ thay đổi danh sách đang tải, không thay đổi tổng ngày.</small>
                {{#if this.reportShowIncome}}<h3 class="sm049-heading sm-tone-green">⬇ Giao dịch thực thu ({{this.report.payment_total}})</h3>{{#each this.reportPayments049Preview.rows key="id" as |r|}}<div class="sm-row"><div><strong>Lượt #{{r.visit_id}}</strong><small>{{r.time}} · {{r.actorLabel}} · {{r.methodLabel}} · {{r.note}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}</div><b>{{r.amountLabel}}</b></div>{{else}}<p>Chưa ghi thu tiền.</p>{{/each}}{{#if this.reportPayments049Preview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.reportPayments049Preview.expanded}} {{on "click" (fn this.toggleCompact "reportPayments049")}}>{{if this.reportPayments049Preview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                <h3 class="sm049-heading sm-tone-teal">＋ Thu tài trợ / thu khác</h3>{{#each this.reportIncomes049Preview.rows key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}}</strong><small>{{r.time}} · {{r.actorLabel}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}</div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}{{#unless r.managed}}<button class="btn btn-small sm-btn-red" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "void_income" r)}}>Hủy</button>{{/unless}}{{/unless}}</div>{{else}}<p>Chưa có khoản thu khác.</p>{{/each}}{{#if this.reportIncomes049Preview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.reportIncomes049Preview.expanded}} {{on "click" (fn this.toggleCompact "reportIncomes049")}}>{{if this.reportIncomes049Preview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                {{/if}}{{#if this.reportShowReceipt}}<h3 class="sm049-heading sm-tone-blue">🧾 Hóa đơn / lượt đã đóng ({{this.report.total}})</h3>
                {{#each this.reportReceipts049Preview.rows key="id" as |r|}}<div class="sm-row"><div><strong>#{{r.id}} · Ô {{r.seat}} · {{if r.guest_name r.guest_name "Khách lẻ"}}</strong><small>{{r.time}} · {{r.statusLabel}}</small></div><b>{{r.paidLabel}}</b>{{#if r.hasDebt}}<button type="button" class="btn btn-small sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" r)}}>Thu nợ</button>{{/if}}<button type="button" class="btn btn-small sm-btn-blue" {{on "click" (fn this.toggleReceipt r.id)}}>Chi tiết</button></div>
                  {{#if r.opened}}<div class="sm-receipt"><p>Trước giảm: {{r.subtotalLabel}} · Giảm: {{r.discountLabel}} · Cấn trừ thưởng: {{r.creditLabel}} · Cọc/cá/giảm nợ: {{r.additionalCreditLabel}}</p>{{#if r.payment_note}}<p>{{r.payment_note}}</p>{{/if}}{{#each r.lineRows key="id" as |l|}}<div class="sm-row {{if l.voided_at 'sm-void'}}"><span>{{l.quantity}} × {{l.name}}</span><b>{{l.total}}</b></div>{{/each}}</div>{{/if}}
                {{else}}<p>Chưa có hóa đơn ngày này.</p>{{/each}}{{#if this.reportReceipts049Preview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.reportReceipts049Preview.expanded}} {{on "click" (fn this.toggleCompact "reportReceipts049")}}>{{if this.reportReceipts049Preview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                <div class="sm-pager">{{#if this.receiptPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "receipt" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.page}}</span>{{#if this.receiptNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "receipt" 1)}}>Sau</button>{{/if}}</div>
                {{/if}}{{#if this.reportShowExpense}}<h3 class="sm049-heading sm-tone-red">⬆ Chi phí ({{this.report.expense_total}})</h3>{{#each this.reportExpenses049Preview.rows key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}}</strong><small>{{r.time}} · {{r.actorLabel}} · {{r.note}} · thực chi {{r.cashLabel}} · cấn trừ {{r.creditLabel}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}</div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}{{#unless r.managed}}<button type="button" class="btn btn-small sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "void_expense" r)}}>Hủy</button>{{/unless}}{{/unless}}</div>{{else}}<p>Chưa ghi chi phí.</p>{{/each}}{{#if this.reportExpenses049Preview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.reportExpenses049Preview.expanded}} {{on "click" (fn this.toggleCompact "reportExpenses049")}}>{{if this.reportExpenses049Preview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                <div class="sm-pager">{{#if this.expensePrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "expense" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.expense_page}}</span>{{#if this.expenseNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "expense" 1)}}>Sau</button>{{/if}}</div>
                {{/if}}<details><summary>☷ Nhật ký thao tác ({{this.report.audit_total}})</summary>{{#each this.audit key="id" as |r|}}<div class="sm-row"><div><strong>{{r.label}}</strong><small>{{r.time}} · {{r.actorLabel}}</small><small>{{r.detail}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Xem chứng từ</a>{{/each}}</div></div>{{/each}}<div class="sm-pager">{{#if this.auditPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "audit" -1)}}>Trước</button>{{/if}}<span>Trang {{this.report.audit_page}}</span>{{#if this.auditNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.paginate "audit" 1)}}>Sau</button>{{/if}}</div></details>
              {{/if}}
            </section>
          {{else if this.showFinance}}
            <section class="sm-panel sm-finance">
              <div class="sm-title"><h2>Đối soát tài chính</h2>
                <div class="sm-actions"><button class="btn btn-primary sm-btn-green" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "add_income" null)}}>+ Ghi thu khác</button><button class="btn sm-btn-red" type="button" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" null)}}>+ Ghi chi / thưởng</button></div>
              </div>
              <div class="sm-toolbar">
                <label class="sm-grow">Chọn chương trình<select value={{this.programId}} disabled={{this.locked}} {{on "change" this.selectProgram}}>{{#each this.selectedPrograms key="value" as |p|}}<option value={{p.value}} selected={{p.selected}}>{{p.label}}</option>{{/each}}</select></label>
                <label>Từ ngày<input type="date" value={{this.financeFrom}} disabled={{this.locked}} {{on "input" (fn this.financeDate "financeFrom")}} /></label>
                <label>Đến ngày<input type="date" value={{this.financeTo}} disabled={{this.locked}} {{on "input" (fn this.financeDate "financeTo")}} /></label>
                <button type="button" class="btn btn-primary sm-btn-blue" disabled={{this.locked}} {{on "click" this.loadFinance}}>Xem đối soát</button>
              </div>
              <div class="sm-toolbar"><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.financePeriod 1)}}>Hôm nay</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.financePeriod 0)}}>Hôm qua</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.financePeriod 7)}}>7 ngày</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.financePeriod -1)}}>Tháng này</button></div><p class="sm-muted">Bỏ trống ngày: chương trình tính toàn thời gian, toàn hồ tính hôm nay. Phần hóa đơn và dư nợ luôn là số hiện tại của nhóm lượt đã chọn. Phần dòng tiền tính theo kỳ đã chọn.</p>
              {{#if this.finance}}
                <div class="sm-title"><h3>{{if this.selectedProgram this.selectedProgram.title "Toàn hồ"}}</h3></div>
                {{#if this.hasProgram}}
                  <div class="sm-actions"><a class="btn" href={{this.programControlPath}}>Điều hành &amp; chấm giải</a><button type="button" class="btn sm-btn-gray" disabled={{this.locked}} {{on "click" (fn this.openForm "save_program_finance" null)}}>Thiết lập phí / ngân sách</button><button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "link_history" null)}}>Gắn lượt đã trả ô</button></div>
                  <p>Nhật ký giải: {{this.finance.summary.unlinked_fish}} con chưa gắn lượt tài chính (không tự tạo hóa đơn).</p><p>Giá áp dụng cho lượt mới: {{this.financePolicy.feeLabel}} · Phụ phí {{this.financePolicy.surchargeLabel}} · Ngân sách {{this.financePolicy.budgetLabel}}</p>
                {{/if}}
                <div class="sm-report-grid">{{#each this.financePrimary key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div><details class="sm024-details"><summary>Chi tiết đối soát</summary><div class="sm-report-grid">{{#each this.financeSecondary key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div></details>
                <details open><summary>▣ Phương thức thanh toán</summary>{{#each this.financeMethods key="method" as |m|}}<div class="sm-row"><strong>{{m.label}}</strong><small>Thu {{m.inLabel}} · Chi {{m.outLabel}}</small><b>{{m.netLabel}}</b></div>{{/each}}</details> <h3>Hóa đơn / lượt câu ({{this.finance.summary.visits}})</h3><label> Lọc lượt trên trang đang tải <select {{on "change" this.setFinanceVisitFilter}}><option value="all">Tất cả</option><option value="due">Còn phải thu</option><option value="active">Đang câu</option><option value="paid">Đã tất toán</option><option value="reward">Có liên kết giải</option></select></label>
                {{#each this.financeVisitRowsPreview.rows key="id" as |v|}}<div class="sm-row sm-finance-invoice"><div><strong>#{{v.id}} · Ô {{v.seat}} {{v.session_ca}} · {{if v.guest_name v.guest_name "Khách lẻ"}}</strong><small>{{v.stateLabel}} · Tổng {{v.totalLabel}} · Thu {{v.paidLabel}} · Cấn {{v.creditLabel}}</small></div><b class="{{if v.canPay "sm-debt-number" "sm-paid-number"}}">{{v.balanceLabel}}</b>
                  {{#if v.canPay}}<button type="button" class="btn btn-small sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "pay" v)}}>Thu tiền</button>{{/if}}
                  {{#if v.tournament_id}}<button type="button" class="btn btn-small sm-btn-purple" disabled={{this.locked}} {{on "click" (fn this.openForm "add_expense" v)}}>Thưởng / cấn</button>{{/if}}
                  {{#if v.canLinkHistory}}<button type="button" class="btn btn-small sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "link_history" v)}}>Gắn giải</button>{{/if}}
                </div>{{else}}<p>Chưa có lượt câu liên kết.</p>{{/each}}{{#if this.financeVisitRowsPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.financeVisitRowsPreview.expanded}} {{on "click" (fn this.toggleCompact "financeVisitRows")}}>{{if this.financeVisitRowsPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                <div class="sm-pager">{{#if this.financePagePrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "visit" -1)}}>Trước</button>{{/if}}<span>Trang lượt {{this.finance.page}}</span>{{#if this.financePageNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "visit" 1)}}>Sau</button>{{/if}}</div>
                <details class="sm048-audit"><summary>👤 Đối soát theo người giao dịch</summary>{{#each this.financeStaff key="value" as |r|}}<div class="sm-row"><strong>{{r.label}}</strong><small>Thu {{r.receivedLabel}} · Chi {{r.spentLabel}}</small><b>{{r.netLabel}}</b></div>{{/each}}<label>Nhật ký giao dịch của<select value={{this.financeActor}} {{on "change" this.selectFinanceActor}}><option value="">Tất cả</option>{{#each this.financeStaff key="value" as |r|}}<option value={{r.value}}>{{r.label}}</option>{{/each}}</select></label><small>Tổng quan ở trên là toàn bộ kỳ đã chọn; bộ lọc chỉ áp dụng nhật ký giao dịch.</small></details>
                {{#if this.openRewards.length}}<details><summary>🎁 Khoản thưởng chưa trả / quà chờ trao (toàn hồ)</summary>{{#each this.openRewards key="id" as |r|}}<div class="sm-row"><div><strong>{{r.name}} · Ô {{r.seat}} {{r.guest}}</strong><small>Hồ phải trả {{r.dueLabel}} · {{r.gift_name}}</small></div>{{#if this.canSettleReward}}<button class="btn sm-btn-purple" type="button" {{on "click" (fn this.openForm "settle_reward" r)}}>Trao / trả</button>{{/if}}</div>{{/each}}</details>{{/if}}
                <h3>Thu tiền lượt ({{this.finance.summary.payment_count}})</h3>
                {{#each this.financePaymentsPreview.rows key="id" as |r|}}<div class="sm-row"><div><strong>Lượt #{{r.visit_id}}</strong><small>{{r.time}} · {{r.actorLabel}} · {{r.methodLabel}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}</div><b>{{r.amountLabel}}</b></div>{{else}}<p>Chưa có giao dịch thực thu.</p>{{/each}}{{#if this.financePaymentsPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.financePaymentsPreview.expanded}} {{on "click" (fn this.toggleCompact "financePayments")}}>{{if this.financePaymentsPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                <h3>Tài trợ / thu khác ({{this.finance.summary.income_count}})</h3>
                {{#each this.financeIncomesPreview.rows key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}}</strong><small>{{r.time}} · {{r.actorLabel}} · {{r.methodLabel}} · {{r.reference}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}</div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}<button type="button" class="btn btn-small sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "void_income" r)}}>Hủy</button>{{/unless}}</div>{{else}}<p>Chưa có.</p>{{/each}}{{#if this.financeIncomesPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.financeIncomesPreview.expanded}} {{on "click" (fn this.toggleCompact "financeIncomes")}}>{{if this.financeIncomesPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                <h3>Chi phí / chi thưởng ({{this.finance.summary.expense_count}})</h3>
                {{#each this.financeExpensesPreview.rows key="id" as |r|}}<div class="sm-row {{if r.voided_at 'sm-void'}}"><div><strong>{{r.name}} · {{r.categoryLabel}}</strong><small>{{r.time}} · {{r.actorLabel}} · {{r.reference}} · Tiền {{r.cashLabel}} · Cấn {{r.creditLabel}}</small>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Ảnh</a>{{/each}}</div><b>{{r.amountLabel}}</b>{{#unless r.voided_at}}{{#unless r.managed}}<button type="button" class="btn btn-small sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.openForm "void_expense" r)}}>Hủy</button>{{/unless}}{{/unless}}</div>{{else}}<p>Chưa có.</p>{{/each}}{{#if this.financeExpensesPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.financeExpensesPreview.expanded}} {{on "click" (fn this.toggleCompact "financeExpenses")}}>{{if this.financeExpensesPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
                <div class="sm-pager">{{#if this.ledgerPrev}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "ledger" -1)}}>Trước</button>{{/if}}<span>Trang giao dịch {{this.finance.ledger_page}}</span>{{#if this.ledgerNext}}<button type="button" class="btn" disabled={{this.locked}} {{on "click" (fn this.financePage "ledger" 1)}}>Sau</button>{{/if}}</div>
              {{/if}}
            </section>
          {{else if this.showFish}}
            <section class="sm-panel sm-041"><div class="sm-title"><h2>Quản lý cá</h2><button type="button" class="btn btn-primary" {{on "click" (fn this.openForm "save_fish_type" null)}}>+ Loại cá</button></div>
              <div class="sm-toolbar"><button type="button" class="btn sm-btn-green" {{on "click" (fn this.openFish "stock" false)}}>🐟 Bồi cá</button><button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openFish "buy" false)}}>↓ Thu mua</button><button type="button" class="btn btn-primary" {{on "click" (fn this.openFish "sell" false)}}>↑ Bán cá</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.openFish "retail" false)}}>🛒 Bán lẻ</button><button type="button" class="btn sm-btn-teal" {{on "click" (fn this.openFish "wholesale" false)}}>▣ Bán thị trường</button><button type="button" class="btn sm-btn-amber" {{on "click" (fn this.openFish "adjust" false)}}>⚖ Điều chỉnh tồn</button></div>
              <div class="sm-report-grid">{{#each this.fishStockMetrics key="label" as |m|}}<div class="sm-tone-teal"><span>{{m.label}}</span><strong>{{m.value}}</strong></div>{{/each}}</div><h3>Bảng giá riêng &amp; tồn tráng</h3><div class="sm-toolbar"><input type="search" placeholder="Tìm loại cá" value={{this.fishTypeQuery}} {{on "input" (fn this.filterFishType "fishTypeQuery")}} /><select aria-label="Lọc loại cá" {{on "change" (fn this.filterFishType "fishTypeState")}}><option value="">Tất cả</option><option value="buy">Đang thu mua</option><option value="stock">Có tồn</option></select></div>{{#each this.filteredFishTypes key="id" as |t|}}<div class="sm048-fish-card sm-tone-teal sm024-fish-card"><div class="sm024-fish-body"><strong>🐟 {{t.name}} · {{t.kgLabel}}</strong><div class="sm048-fish-prices"><span>Mua <b>{{t.buyLabel}}/kg</b></span><span>Buôn <b>{{t.wholesaleLabel}}/kg</b></span><span>Lẻ <b>{{t.retailLabel}}/kg</b></span></div><small>Giá vốn {{t.costLabel}} · Bình quân {{t.avgLabel}}/kg · {{if t.buy_active "Đang thu mua" "Ngừng thu mua"}}</small></div><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.openForm "save_fish_type" t)}}>✎ Sửa</button></div>{{else}}<p>Tạo loại cá và ba mức giá trước khi lập phiếu.</p>{{/each}}
              <h3>Công nợ cá</h3>{{#each this.fishOpen key="id" as |r|}}<div class="sm-row"><div><strong>#{{r.id}} · {{r.label}}</strong><small>{{r.party}} · {{r.time}}</small></div><b>{{r.balanceLabel}}</b><button type="button" class="btn sm-btn-green" {{on "click" (fn this.openForm "fish_settlement" r)}}>▣ Thanh toán</button></div>{{else}}<p>Không còn phiếu cá chưa thanh toán.</p>{{/each}}
              <details class="sm047-dashboard"><summary>☷ Lịch sử giao dịch theo ngày</summary><div class="sm-toolbar"><label>Từ ngày<input type="date" value={{this.fishHistoryFrom}} {{on "input" (fn this.fishHistoryFilter "fishHistoryFrom")}} /></label><label>Đến ngày<input type="date" value={{this.fishHistoryTo}} {{on "input" (fn this.fishHistoryFilter "fishHistoryTo")}} /></label><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.fishHistoryLoad 1)}}>Xem</button></div><div class="sm-toolbar"><input placeholder="Tìm tên cá, đối tác, mã phiếu" value={{this.fishHistoryQuery}} {{on "input" (fn this.fishHistoryFilter "fishHistoryQuery")}} /><select {{on "change" (fn this.fishHistoryFilter "fishHistoryKind")}}><option value="">Tất cả</option><option value="buy">Thu mua</option><option value="sell">Bán cá</option><option value="stock">Bồi</option></select><select {{on "change" (fn this.fishHistoryFilter "fishHistoryStatus")}}><option value="">Tất cả</option><option value="due">Còn nợ</option><option value="paid">Đã tất toán</option></select></div><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.fishHistoryLoad 1)}}>Áp dụng bộ lọc</button>{{#each this.fishHistoryRows key="id" as |r|}}<details class="sm-receipt"><summary>#{{r.id}} · {{r.label}} · {{r.totalLabel}} · {{r.time}}</summary><small>👤 {{r.actorLabel}}</small>{{#each r.lines key="fish_type_id" as |x|}}<div>{{x.display}}</div>{{/each}}<small>Đã trả {{r.paidLabel}} · Còn {{r.balanceLabel}}</small>{{#if r.hasDebt}}<button type="button" class="btn sm-btn-green" {{on "click" (fn this.openForm "fish_settlement" r)}}>Thanh toán</button>{{/if}}</details>{{/each}}{{#if this.fishHistoryPrev}}<button type="button" class="btn" {{on "click" (fn this.fishHistoryPage -1)}}>Trước</button>{{/if}}{{#if this.fishHistoryNext}}<button type="button" class="btn" {{on "click" (fn this.fishHistoryPage 1)}}>Sau</button>{{/if}}</details><h3>Phiếu cá gần đây</h3>{{#each this.fishDocumentsPreview.rows key="id" as |r|}}<details class="sm-receipt"><summary>#{{r.id}} · {{r.label}} · {{r.totalLabel}} · {{r.time}}</summary><small>👤 {{r.actorLabel}}</small><p>{{r.party}} · {{r.note}} · {{r.reason}}</p>{{#each r.lines key="fish_type_id" as |x|}}<div class="sm-row"><span>{{x.display}}</span></div>{{/each}}<p>Gốc {{r.originalLabel}} · Giá vốn {{r.costLabel}} · Tiền thực {{r.paidLabel}} · Cấn {{r.offsetLabel}} · Hóa đơn {{r.invoiceLabel}} · Còn {{r.balanceLabel}}</p><small>{{r.attachment_ref}}</small></details>{{else}}<p>Chưa có phiếu cá.</p>{{/each}}{{#if this.fishDocumentsPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.fishDocumentsPreview.expanded}} {{on "click" (fn this.toggleCompact "fishDocuments")}}>{{if this.fishDocumentsPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}<p class="sm-muted">Xem toàn bộ theo khoảng ngày ở Thống kê. Phiếu đã ghi không sửa trực tiếp.</p>
            </section>
            <section class="sm-panel sm-fish-v045 sm049-ring">
              <h3>🎁 Lịch sử trao thưởng &amp; công nợ phải trả (toàn hồ)</h3><div class="sm-report-grid"><div class="sm-tone-amber"><span>Còn phải trả cần thủ</span><strong>{{this.rewardsDue}}</strong></div><div class="sm-tone-purple"><span>Quà chờ trao</span><strong>{{this.extension.gift_pending}}</strong></div></div>
              {{#each this.rewardClaims key="id" as |r|}}<div class="sm-receipt {{if r.voided_at "sm-void"}}"><strong>#{{r.id}} · {{r.name}} · {{r.quantity}} phần · {{r.amountLabel}}</strong><small>Cấn {{r.creditLabel}} · Đã trả {{r.paidLabel}} · Còn {{r.dueLabel}} · Lượt #{{r.visit_id}}</small>{{#if r.gift_name}}<small>{{r.gift_name}} · {{if r.giftPending "Chờ trao" "Đã trao"}}</small>{{/if}}<div class="sm-toolbar">{{#if r.canSettle}}<button type="button" class="btn sm-btn-green" {{on "click" (fn this.openForm "settle_reward" r)}}>Trao / cấn trừ</button>{{/if}}{{#if r.canVoid}}<button type="button" class="btn sm-btn-red" {{on "click" (fn this.openForm "void_reward" r)}}>Hủy thưởng</button>{{/if}}</div></div>{{else}}<p>Chưa ghi nhận thưởng.</p>{{/each}}
            </section>
          {{else if this.showBusiness}}
            <section class="sm-panel sm-041 sm-business-panel sm049-report"><div class="sm-title"><h2>▥ Thống kê kinh doanh</h2>{{#if this.showCloseAdd}}<button type="button" class="btn sm-btn-green" {{on "click" (fn this.openForm "close_day" null)}}>Chốt sổ cuối ngày</button>{{/if}}</div><div class="sm-toolbar"><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.bizPeriod 1)}}>Hôm nay</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.bizPeriod 7)}}>7 ngày</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.bizPeriod 30)}}>30 ngày</button><button type="button" class="btn sm-btn-blue" {{on "click" this.bizMonth}}>Tháng này</button></div><div class="sm-toolbar"><label>Từ ngày<input type="date" value={{this.bizFrom}} {{on "input" (fn this.bizField "bizFrom")}} /></label><label>Đến ngày<input type="date" value={{this.bizTo}} {{on "input" (fn this.bizField "bizTo")}} /></label><button type="button" class="btn btn-primary sm-btn-blue" {{on "click" (fn this.loadBusiness 1)}}>Xem báo cáo</button></div>
              {{#if this.business}}{{#each this.businessPrimary key="label" as |g|}}<div class="sm049-metric-group"><h3>{{g.label}}</h3><div class="sm-report-grid">{{#each g.rows key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div></div>{{/each}}<details class="sm024-details"><summary>Chi tiết kinh doanh</summary>{{#each this.businessSecondary key="label" as |g|}}<div class="sm049-metric-group"><h3>{{g.label}}</h3><div class="sm-report-grid">{{#each g.rows key="label" as |r|}}<div class={{r.tone}}><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div></div>{{/each}}</details>
              {{#if this.previousCash}}<div class="sm049-form-banner sm-tone-blue"><strong>⇄ So sánh kỳ liền trước ({{this.previousCash.from}} – {{this.previousCash.to}})</strong><small>Thu {{this.previousCash.received}} · Chi {{this.previousCash.spent}} · Thu trừ chi {{this.previousCash.net}}</small><b>Chênh lệch thu trừ chi: {{this.previousCash.change}}</b></div>{{/if}}<p class="sm-muted">Thu trừ chi là dòng tiền; dư nợ là tại thời điểm xem. Không phải lợi nhuận kế toán.</p>
              <div class="sm024-charts"><section class="sm024-details"><h3>📈 Dòng tiền theo ngày</h3><small>🟢 Thực thu · 🔴 Thực chi</small><div class="sm024-chart-scroll"><div class="sm024-chart-columns">{{#each this.businessChartRows key="day" as |r|}}<div class="sm024-chart-day" title={{r.tooltip}}><div class="sm024-pair"><progress class="sm024-in" value={{r.inBar}} max="100" aria-label={{r.receivedLabel}}></progress><progress class="sm024-out" value={{r.outBar}} max="100" aria-label={{r.expenseLabel}}></progress></div><small>{{r.shortDay}}</small></div>{{/each}}</div></div></section><section class="sm024-details"><h3>🧾 Cơ cấu giá trị hóa đơn</h3>{{#each this.invoiceMix key="label" as |r|}}<div class="sm-bar-row"><div class="sm-row"><span>{{r.label}}</span><b>{{r.value}}</b></div><progress value={{r.percent}} max="100" aria-label={{r.label}}></progress></div>{{/each}}</section></div><details class="sm-daily-report sm049-chart"><summary>Chi tiết dòng tiền từng ngày</summary>{{#each this.businessDaily key="day" as |r|}}<div class="sm049-chart-row"><strong>{{r.day}} · Ròng {{r.netLabel}}</strong><div><small class="sm-paid-number">Thu {{r.receivedLabel}}</small><progress class="sm049-in" value={{r.inBar}} max="100" aria-label="Thực thu"></progress><small class="sm-expense-number">Chi {{r.expenseLabel}}</small><progress class="sm049-out" value={{r.outBar}} max="100" aria-label="Thực chi"></progress></div></div>{{/each}}</details><h3 class="sm049-heading sm-tone-teal">🛒 Dịch vụ bán nhiều</h3>{{#each this.businessServiceBarsPreview.rows key="name" as |r|}}<div class="sm-bar-row sm-service-bar"><div class="sm-row"><span>{{r.name}}</span><b>{{r.quantity}}</b></div><progress value={{r.bar}} max="100" aria-label={{r.name}}></progress></div>{{/each}}{{#if this.businessServiceBarsPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.businessServiceBarsPreview.expanded}} {{on "click" (fn this.toggleCompact "businessServiceBars")}}>{{if this.businessServiceBarsPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}
              <details class="sm049-chart"><summary>🎣 Ô sử dụng nhiều</summary>{{#each this.businessSeatBarsPreview.rows key="seat" as |r|}}<div class="sm-bar-row sm-seat-bar"><div class="sm-row"><span>Ô {{r.seat}}</span><b>{{r.count}} lượt</b></div><progress value={{r.bar}} max="100" aria-label="Ô {{r.seat}}"></progress></div>{{/each}}{{#if this.businessSeatBarsPreview.more}}<button type="button" class="btn sm024-more" aria-expanded={{this.businessSeatBarsPreview.expanded}} {{on "click" (fn this.toggleCompact "businessSeatBars")}}>{{if this.businessSeatBarsPreview.expanded "Thu gọn" "Xem thêm"}}</button>{{/if}}</details><details class="sm049-chart"><summary>🕒 Khung giờ nhận ô nhiều</summary>{{#each this.businessPeak key="hour" as |r|}}<div class="sm-row"><span>{{r.label}}</span><b>{{r.count}} lượt</b></div>{{else}}<small>Chưa có lượt trong kỳ.</small>{{/each}}</details><details class="sm049-chart"><summary>👤 Thu chi theo người ghi</summary>{{#each this.businessStaff key="actor_id" as |r|}}<div class="sm-row"><div><strong>{{r.label}}</strong><small>Thu {{r.receivedLabel}} · Chi {{r.spentLabel}}</small></div><b>{{r.netLabel}}</b></div>{{else}}<small>Chưa có giao dịch.</small>{{/each}}</details>
              {{#if this.business.managed_fish}}<h3 class="sm049-heading sm-tone-teal">🐟 Thống kê cá theo khoảng ngày</h3><div class="sm-report-grid"><div class="sm-tone-teal"><span>↻ Cá lật vợt</span><strong>{{this.business.managed_fish.flip_claims}}</strong></div><div class="sm-tone-purple"><span>◇ Khuyên đã ghi</span><strong>{{this.business.managed_fish.ring_claims}}</strong></div></div>{{#each this.periodFish key="key" as |r|}}<div class="sm-row"><span>{{r.name}} · {{r.label}}</span><strong>{{r.events}} lượt · {{r.quantityLabel}}</strong></div>{{/each}}{{/if}}
              <h3 class="sm-fish-heading">Thu mua / bồi / bán cá</h3>{{#each this.businessFish key="label" as |r|}}<div class="sm-row"><span>{{r.label}} · {{r.kg}}</span><b>{{r.amount}}</b></div>{{/each}}
              <details class="sm-fish-heading"><summary>Lịch sử phiếu cá ({{this.business.fish_total}})</summary>{{#each this.fishHistory key="id" as |r|}}<div class="sm-receipt"><strong>#{{r.id}} · {{r.label}} · {{r.totalLabel}}</strong><small>{{r.time}} · {{r.party}} · {{r.actorLabel}}</small>{{#each r.lines key="fish_type_id" as |x|}}<div>{{x.display}}</div>{{/each}}<p>Tiền thực {{r.paidLabel}} · Cấn {{r.offsetLabel}} · Còn {{r.balanceLabel}}</p>{{#each r.settlementRows key="id" as |x|}}<small>{{x.time}} · {{x.actorLabel}} · {{x.methodLabel}} · {{x.amountLabel}}</small>{{/each}}</div>{{/each}}</details>
              <details><summary>Lịch sử đặt ô ({{this.business.booking_total}})</summary>{{#each this.businessBookings key="id" as |r|}}<div class="sm-row"><span>Ô {{r.seat}} · {{r.guest_name}} · {{r.time}}</span><b>{{r.label}} · {{r.deposit}}</b></div>{{/each}}</details>
              <details class="sm048-audit"><summary>☷ Nhật ký thao tác ({{this.business.audit_total}})</summary><div class="sm-toolbar"><label>Tài khoản<select value={{this.bizActor}} {{on "change" (fn this.bizAuditField "bizActor")}}>{{#each this.bizActors key="value" as |o|}}<option value={{o.value}}>{{o.label}}</option>{{/each}}</select></label><label>Nhóm<select value={{this.bizCategory}} {{on "change" (fn this.bizAuditField "bizCategory")}}>{{#each this.bizCategories key="value" as |o|}}<option value={{o.value}}>{{o.label}}</option>{{/each}}</select></label><label>Thao tác<select value={{this.bizOperation}} {{on "change" (fn this.bizAuditField "bizOperation")}}>{{#each this.bizOperations key="value" as |o|}}<option value={{o.value}}>{{o.label}}</option>{{/each}}</select></label><label>Tìm kiếm<input type="search" value={{this.bizQuery}} placeholder="Tên, số ô, nội dung" {{on "input" (fn this.bizAuditField "bizQuery")}} /></label><label>Số dòng<select value={{this.bizAuditSize}} {{on "change" (fn this.bizAuditField "bizAuditSize")}}><option value="20">20</option><option value="50">50</option><option value="100">100</option></select></label><button type="button" class="btn sm-btn-blue" {{on "click" this.applyAudit}}>Lọc nhật ký</button></div>{{#each this.auditGroups key="day" as |g|}}<h4>📅 {{g.day}}</h4>{{#each g.rows key="id" as |r|}}<div class="sm048-audit-row {{r.tone}}"><strong>{{r.label}}</strong><small>{{r.time}} · {{r.actorLabel}}{{#if r.seat}} · Ô {{r.seat}}{{/if}}{{#if r.guest}} · {{r.guest}}{{/if}}</small><p>{{r.detail}}</p>{{#each r.images key="id" as |img|}}<a href={{img.url}} target="_blank" rel="noopener noreferrer">📎 Chứng từ</a>{{/each}}</div>{{/each}}{{else}}<small>Không có thao tác phù hợp.</small>{{/each}}<div class="sm-pager">{{#if this.bizAuditPrev}}<button type="button" class="btn" {{on "click" (fn this.bizAuditPage -1)}}>Trước</button>{{/if}}<span>Trang nhật ký {{this.business.audit_page}}</span>{{#if this.bizAuditNext}}<button type="button" class="btn" {{on "click" (fn this.bizAuditPage 1)}}>Sau</button>{{/if}}</div></details>
              <div class="sm-pager">{{#if this.businessPrev}}<button type="button" class="btn" {{on "click" (fn this.bizPage -1)}}>Trước</button>{{/if}}<span>Trang {{this.business.page}}</span>{{#if this.businessNext}}<button type="button" class="btn" {{on "click" (fn this.bizPage 1)}}>Sau</button>{{/if}}</div>{{/if}}

              <h3 class="sm-close-heading">Sổ đã chốt</h3>{{#each this.closures key="id" as |r|}}<details class="sm-receipt"><summary>{{r.business_day}} · Thu {{r.received}} · Chi {{r.spent}} · Ròng {{r.net}}</summary><p>Chốt {{r.time}} · ID {{r.actor_id}} · Nợ cũ {{r.debt}} · Ô mở {{r.snapshot.open_visits}}</p>{{#if r.snapshot.cash_count}}<p>Tiền mặt đầu ngày {{r.snapshot.cash_count.opening}} · Dự kiến {{r.snapshot.cash_count.expected}} · Thực đếm {{r.snapshot.cash_count.actual}} · Chênh lệch {{r.snapshot.cash_count.variance}} đ · {{r.snapshot.cash_count.reason}}</p>{{/if}}</details>{{else}}<p>Chưa chốt sổ ngày nào.</p>{{/each}}
            </section>
          {{else if this.showInventory}}
            <section class="sm-panel sm-fish-v045"><div class="sm-title sm0412-stock-head"><h2>Quản lý tồn cá &amp; bồi cá</h2><div class="sm0412-stock-buttons">{{#if this.inventoryEnabled}}{{#if this.readyInventory}}<button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "inventory_stock" null)}}>+ Bồi cá ngoài</button><button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "inventory_stock" this.transferStockPreset)}}>⇄ Bồi từ tráng</button>{{/if}}{{/if}}</div></div>
              <details class="sm0412-stock-help"><summary>Cách tính tồn cá</summary><p class="sm-muted">Tồn theo số liệu nhà hồ ghi nhận. Trắm đen tính con; loại khác tính kg ước lượng. Cá chờ xử lý chưa trừ tồn; cá lật vợt đã thả lại không giảm tồn.</p></details>
              {{#each this.inventoryTypes key="id" as |f|}}
                <div class="sm-receipt sm048-stock-card sm0412-stock-card">
                  <div class="sm0412-stock-name"><strong>{{f.name}}</strong>{{#if f.tracking_unit}}<small>{{f.unitLabel}} · {{if f.inventory_ready "Đã đối soát" "Cần đối soát"}}</small>{{/if}}</div>
                  {{#if f.tracking_unit}}<div class="sm-report-grid"><div class="sm-tone-teal"><span>🐟 Trong hồ</span><strong>{{f.lakeLabel}}</strong></div><div class="sm-tone-blue"><span>▦ Trong tráng</span><strong>{{f.trangLabel}}</strong></div></div>
                  <small class="sm-muted">Bồi gần nhất {{f.lastStock}} · Chờ {{f.pendingLabel}} ({{f.pending_unknown}} lượt chưa cân)</small>{{#if f.low}}<small class="sm-alert">Tồn dưới ngưỡng</small>{{/if}}{{/if}}
                  {{#if this.isOwner}}{{#if this.inventoryEnabled}}<div class="sm0412-stock-buttons"><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.openForm "inventory_type" f)}}>Thiết lập</button>{{#if f.tracking_unit}}<button type="button" class="btn sm-btn-amber" {{on "click" (fn this.openForm "inventory_reconcile" f)}}>{{if f.inventory_ready "⚖ Điều chỉnh tồn" "+ Nhập tồn đầu"}}</button>{{/if}}</div>{{/if}}{{/if}}
                </div>
              {{else}}<p>Khai báo loại cá tại Thiết lập → Danh mục cá trước.</p>{{/each}}
              <h3>Diễn biến hôm nay</h3>{{#each this.todayFish key="key" as |r|}}<div class="sm-row"><span>{{r.name}} · {{r.label}}</span><strong>{{r.events}} lượt · {{r.quantityLabel}}{{#if r.unknown}} · {{r.unknown}} chưa cân{{/if}}</strong></div>{{/each}}
              <h3>Lịch sử cá ({{this.extension.movement_total}} bản ghi)</h3><div class="sm-toolbar"><label>Từ ngày<input type="date" value={{this.invFrom}} {{on "input" (fn this.invFilter "invFrom")}} /></label><label>Đến ngày<input type="date" value={{this.invTo}} {{on "input" (fn this.invFilter "invTo")}} /></label><label>Loại cá<select {{on "change" (fn this.invFilter "invFish")}}>{{#each this.invSpecies key="value" as |f|}}<option value={{f.value}} selected={{f.selected}}>{{f.label}}</option>{{/each}}</select></label><button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.loadInventory 1)}}>Lọc</button><button type="button" class="btn" {{on "click" this.resetInv}}>Gần nhất</button></div>
              <div class="sm-report-grid">{{#each this.stockStats key="label" as |r|}}<div class="sm-tone-teal"><span>{{r.label}}</span><strong>{{r.value}}</strong></div>{{/each}}</div><p class="sm-muted">Bồi từ ngoài có thể phát sinh chi phí. Chuyển từ tráng không ghi chi lần nữa. Tổng quan theo kỳ của toàn hồ; nhật ký lọc theo loại.</p>
              {{#each this.inventoryMovements key="id" as |r|}}<div class="sm-receipt"><div class="sm-row"><div><strong>#{{r.id}} · {{r.label}} · {{r.name}} · {{r.quantityLabel}}</strong><small>{{r.outcomeLabel}} · Thực tế {{r.time}} · Nhập {{r.recorded}} · ID {{r.actor_id}}</small><small>{{r.note}}</small></div></div><div class="sm-toolbar">{{#if r.pending}}<button type="button" class="btn sm-btn-green" {{on "click" (fn this.openForm "resolve_fish" r)}}>Xử lý</button>{{/if}}{{#if r.canVoid}}<button type="button" class="btn sm-btn-red" {{on "click" (fn this.openForm "void_managed_catch" r)}}>Hủy báo cá</button>{{/if}}{{#if r.canReward}}{{#if this.showFlip}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openForm "claim_reward" r)}}>Ghi thưởng</button>{{else if this.showRing}}<button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openForm "claim_reward" r)}}>Ghi khuyên</button>{{/if}}{{/if}}</div></div>{{else}}<small>Chưa có lịch sử.</small>{{/each}}
              {{#if this.invHistory}}<div class="sm-pager">{{#if this.invPrev}}<button type="button" class="btn" {{on "click" (fn this.invPage -1)}}>Trước</button>{{/if}}<span>Trang {{this.invHistory.page}} · {{this.invHistory.total}} bản ghi</span>{{#if this.invNext}}<button type="button" class="btn" {{on "click" (fn this.invPage 1)}}>Sau</button>{{/if}}</div>{{/if}}
            </section>
          {{else if this.showSettings}}
            <section class="sm-panel sm-settings-v045">
              <div class="sm-title"><h2>Thiết lập hồ</h2><small>v0.4.25 Beta</small></div>
              {{#if this.settingsReady}}<div class="sm-toolbar sm024-settings-tabs">{{#each this.settingsSections key="id" as |t|}}<button type="button" aria-pressed={{t.active}} class="btn {{if t.active "sm-btn-teal" "sm-btn-gray"}}" data-setting={{t.id}} {{on "click" (fn this.switchSetting t.id)}}>{{t.label}}</button>{{/each}}</div>{{/if}}
              {{#if this.settingsReady}}
              {{#if this.settingFeatures}}
                <p>Thiết lập riêng cho hồ này. Tắt chức năng không xóa lịch sử. Nhận ô, thanh toán, trả ô, lịch sử và thiết lập luôn giữ lại.</p>
                <p class="sm-muted">Bật Tồn cá &amp; bồi cá và Báo / cân cá trước khi bật Lật vợt, Khuyên hoặc Tổng quan cá. Khi bật lại tồn cá, cần đối soát tồn trước khi dùng.</p>
                <input placeholder="Tìm chức năng" value={{this.moduleQuery}} {{on "input" this.settingQuery}} />
                {{#each this.moduleSections key="label" as |g|}}<details class="sm-config-group" open><summary>{{g.label}}</summary>{{#each g.rows key="key" as |r|}}
                  <div class="sm-row">
                    <div><strong>{{r.label}}</strong><small>{{if r.enabled "Đang bật" "Đang tắt"}}</small></div>
                    <button type="button" class="btn {{if r.enabled "sm-btn-green" "sm-btn-gray"}}" aria-pressed={{r.enabled}} disabled={{this.settingsLocked}} {{on "click" (fn this.toggleModule r)}}>{{if r.enabled "Tắt" "Bật"}}</button>
                  </div>
                {{/each}}</details>{{/each}}
              {{else if this.settingLayout}}
                <div class="sm-layout-v046">
                  <div class="sm-layout-tabs">{{#each this.layoutSections key="id" as |t|}}<button type="button" class="btn {{if t.active "sm-btn-teal" "sm-btn-gray"}}" aria-pressed={{t.active}} {{on "click" (fn this.switchLayout t.id)}}>{{t.label}}</button>{{/each}}</div>
                  <p class="sm-muted">Cấu hình dùng chung toàn hồ, tự lưu khi thao tác thành công. Ẩn không tắt nghiệp vụ hoặc thay đổi quyền.</p>
                  <div class="sm-layout-preview"><h3>Xem trước các mục đang hiện</h3><div class="sm-toolbar {{if this.layoutNav "sm-nav-v045"}}">{{#each this.layoutPreview key="id" as |r|}}<span class="btn {{r.tone}}"><span aria-hidden="true">{{r.icon}}</span> {{r.label}}</span>{{/each}}</div></div>
                  <div class="sm-toolbar"><button type="button" class="btn sm-btn-green" disabled={{this.settingsLocked}} {{on "click" this.showAllLayout}}>✓ Hiện tất cả</button><button type="button" class="btn sm-btn-gray" disabled={{this.settingsLocked}} {{on "click" this.resetLayout}}>↻ Mặc định</button></div>
                  {{#each this.layoutRows key="id" as |r|}}
                    <div class="sm-layout-row {{r.rowTone}}" {{on "dragover" this.allowLayoutDrop}} {{on "drop" (fn this.dropLayout r)}}>
                      <span class="sm-layout-drag" draggable="true" title="Kéo để sắp xếp" aria-hidden="true" {{on "dragstart" (fn this.beginLayoutDrag r)}} {{on "dragend" this.endLayoutDrag}}>⠿</span>
                      <span class="sm-layout-number">{{r.index}}</span><span class="sm-layout-icon" aria-hidden="true">{{r.icon}}</span>
                      <div class="sm-layout-name"><strong>{{r.label}}</strong><small>{{r.status}}</small></div>
                      <button type="button" class="btn sm-layout-switch {{if r.shown "sm-btn-green" "sm-btn-gray"}}" role="switch" aria-checked={{r.shown}} aria-label={{r.label}} disabled={{r.visibilityDisabled}} {{on "click" (fn this.toggleLayout r)}}>{{if r.core "🔒 Giữ" (if r.shown "Hiện" "Ẩn")}}</button>
                      <div class="sm-layout-arrows"><button type="button" class="btn" aria-label="Chuyển lên" disabled={{r.upDisabled}} {{on "click" (fn this.orderItem r.group r.id -1)}}>↑</button><button type="button" class="btn" aria-label="Chuyển xuống" disabled={{r.downDisabled}} {{on "click" (fn this.orderItem r.group r.id 1)}}>↓</button></div>
                    </div>
                  {{/each}}
                  <details><summary>Thiết lập nhóm Tổng quan</summary>{{#each this.dashboardSettings key="id" as |x|}}<div class="sm-row"><span>{{x.index}} · {{x.label}}</span><button type="button" class="btn" {{on "click" (fn this.dashboardMove x.id -1)}}>↑</button><button type="button" class="btn" {{on "click" (fn this.dashboardMove x.id 1)}}>↓</button><button type="button" class="btn sm-btn-blue" {{on "click" (fn this.dashboardToggle x.id)}}>{{if x.hidden "Hiện" "Ẩn"}}</button></div>{{/each}}</details><label class="sm-overview-setting">▥ Hiển thị tổng quan hồ <select disabled={{this.settingsLocked}} {{on "change" this.setOverview}}>{{#each this.overviewModes key="id" as |m|}}<option value={{m.id}} selected={{m.selected}}>{{m.label}}</option>{{/each}}</select></label>
                </div>
              {{/if}}
              {{else}}
                <p class="sm-alert">Thiết lập mở rộng chưa sẵn sàng: cần quyền chủ hồ hoặc API Manager v0.4.8. Kiểm tra phiên bản máy chủ và tải lại trang.</p>
              {{/if}}
            </section>
            {{#if this.settingMembers}}
              <section class="sm-panel sm-settings-v045">
                <div class="sm-title"><h2>Chia sẻ quản lý ({{this.members.length}}/10)</h2><button type="button" class="btn sm-btn-blue" disabled={{this.memberAddBlocked}} {{on "click" (fn this.openForm "save_member" null)}}>+ Thêm tài khoản</button></div>
                <p>Nhập username Discourse đã có tài khoản. Chỉ chủ hồ có quyền thêm, sửa và thu hồi quyền. Không chia sẻ quyền xóa hồ hoặc quyền giải đấu Live.</p>
                <p class="sm-muted">Không cấp quyền xem đầy đủ nếu chỉ cần báo cá. Quyền xem đầy đủ bao gồm số liệu tài chính và khách hàng.</p>
                {{#each this.members key="id" as |r|}}
                  <div class="sm-row"><div><strong>{{r.username}}</strong><small>{{r.levelLabel}}</small><details><summary>Xem quyền</summary><small>{{r.permissionLabel}}</small></details></div><div class="sm-toolbar">
                    <button type="button" class="btn sm-btn-blue" disabled={{this.settingsLocked}} {{on "click" (fn this.openForm "save_member" r)}}>Sửa quyền</button>
                    <button type="button" class="btn sm-btn-red" disabled={{this.settingsLocked}} {{on "click" (fn this.revokeMember r)}}>Thu hồi</button>
                  </div></div>
                {{else}}<p>Chưa chia sẻ cho tài khoản nào.</p>{{/each}}
              </section>
            {{/if}}
            {{#if this.settingCatalog}}
            <section class="sm-panel sm-settings-v045 sm049-catalog"><div class="sm-title"><h2>🐟 Danh mục cá &amp; giá lật vợt</h2></div>
              <div class="sm-toolbar"><button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openForm "save_fish_group" null)}}>＋ Nhóm cá</button><button type="button" class="btn sm-btn-green" {{on "click" (fn this.openForm "save_fish_catalog" null)}}>＋ Loại cá</button></div>
              <p class="sm-muted">Dùng chung cho báo cá, bồi cá, thu mua, bán cá, lật vợt và khuyên. Xóa dữ liệu đã sử dụng sẽ chuyển sang ngừng dùng, không xóa lịch sử.</p>
              {{#each this.catalogGroups key="id" as |g|}}<details class="sm-config-group sm0411-catalog-group {{g.tone}}">
                <summary><span>🐟 {{g.label}}</span><small>{{g.rows.length}} loại{{#if this.showRing}} · {{g.ringRows.length}} khuyên{{/if}}</small></summary>
                {{#if g.id}}<div class="sm0411-catalog-actions"><button type="button" class="btn sm0411-subtle" {{on "click" (fn this.openForm "save_fish_catalog" g.newFish)}}>＋ Loại cá</button>{{#if this.showRing}}<button type="button" class="btn sm0411-subtle" {{on "click" (fn this.openForm "save_reward_rule" g.newRing)}}>◇ Thêm khuyên</button>{{/if}}<details class="sm0411-menu"><summary aria-label="Quản lý nhóm">⋯</summary><div><button type="button" class="btn" {{on "click" (fn this.openForm "save_fish_group" g)}}>✎ Sửa tên nhóm</button><button type="button" class="btn" {{on "click" (fn this.moveFishGroup g.id -1)}}>↑ Lên trên</button><button type="button" class="btn" {{on "click" (fn this.moveFishGroup g.id 1)}}>↓ Xuống dưới</button><button type="button" class="btn sm0411-danger" {{on "click" (fn this.removeFishGroup g)}}>Xóa nhóm</button></div></details></div>{{/if}}
                {{#each g.rows key="id" as |f|}}<div class="sm0411-fish-row"><div class="sm0411-line"><div><strong>{{f.name}}</strong><small>{{f.unitLabel}} · {{if f.catalog_active "Đang dùng" "Ngừng dùng"}}</small></div><details class="sm0411-menu"><summary aria-label="Quản lý loại cá">⋯</summary><div><button type="button" class="btn" {{on "click" (fn this.openForm "save_fish_catalog" f)}}>✎ Sửa loại cá</button>{{#if this.showFlip}}<button type="button" class="btn" {{on "click" (fn this.openForm "save_reward_rule" f.newFlip)}}>＋ Giá lật vợt</button>{{/if}}<button type="button" class="btn sm0411-danger" {{on "click" (fn this.removeFish f)}}>Xóa loại cá</button></div></details></div>
                  {{#if this.showFlip}}{{#each f.flipRows key="id" as |r|}}<div class="sm0411-line sm0411-rate"><div><small>{{r.rateName}} · {{if r.active "Đang áp dụng" "Đã tắt"}}</small><strong>{{r.amountLabel}}{{r.unitPriceLabel}}</strong></div><details class="sm0411-menu"><summary aria-label="Quản lý giá">⋯</summary><div><button type="button" class="btn" {{on "click" (fn this.openForm "save_reward_rule" r)}}>✎ Sửa giá</button><button type="button" class="btn sm0411-danger" {{on "click" (fn this.removeRewardRule r)}}>Xóa giá</button></div></details></div>{{else}}<button type="button" class="btn sm0411-subtle" {{on "click" (fn this.openForm "save_reward_rule" f.newFlip)}}>＋ Giá lật vợt</button>{{/each}}{{/if}}
                </div>{{else}}<small>Chưa khai báo loại cá.</small>{{/each}}
                {{#if this.showRing}}{{#each g.ringRows key="id" as |r|}}<div class="sm0411-line"><div><small>◇ Khuyên nhóm</small><strong>{{r.name}} · {{r.amountLabel}}</strong></div><button type="button" class="btn sm0411-subtle" {{on "click" (fn this.openForm "save_reward_rule" r)}}>✎ Sửa</button></div>{{/each}}{{/if}}
              </details>{{/each}}
              {{#unless this.showFlip}}<small>Bật Lật vợt trong Bật / tắt chức năng để thiết lập giá.</small>{{/unless}}
            </section>
            {{#if this.showRing}}<section class="sm-panel sm-settings-v045 sm049-ring">
              <div class="sm-title"><h2>◇ Khuyên trên cá</h2><button type="button" class="btn sm-btn-purple" {{on "click" (fn this.openForm "save_reward_rule" this.ringPreset)}}>＋ Loại khuyên</button></div>
              <p class="sm-muted">Một loại khuyên có thể áp dụng cho nhiều nhóm. Không chọn nhóm hoặc cá = dùng chung. Số lần thưởng độc lập với số khuyên vật lý.</p>
              {{#each this.ringRules key="id" as |r|}}<details class="sm-config-group sm-tone-purple sm049-ring-card sm0411-ring"><summary><span>◇ {{r.name}}</span><small>{{r.amountLabel}} · {{if r.track_stock r.ring_total "Không theo dõi"}}{{if r.track_stock " khuyên"}}</small></summary><div class="sm0411-line">{{#if r.sample}}<img class="sm049-ring-photo" src={{r.sample}} alt="Ảnh mẫu khuyên" />{{else}}<span class="sm049-ring-icon">◇</span>{{/if}}<div><strong>{{r.name}} · {{r.amountLabel}}</strong><small>{{r.scopeLabel}} · {{r.gift_name}} · {{if r.active "Đang áp dụng" "Đã tắt"}}</small><small>{{r.from}} – {{r.to}} · Ưu tiên {{r.priority}}</small></div><details class="sm0411-menu"><summary aria-label="Quản lý khuyên">⋯</summary><div><button type="button" class="btn" {{on "click" (fn this.openForm "save_reward_rule" r)}}>✎ Sửa khuyên</button><button type="button" class="btn sm0411-danger" {{on "click" (fn this.removeRewardRule r)}}>Xóa khuyên</button></div></details></div>
              {{#if r.track_stock}}<div class="sm-report-grid"><div class="sm-tone-teal"><span>🐟 Trong hồ</span><strong>{{r.ring_lake}} khuyên</strong></div><div class="sm-tone-blue"><span>▦ Trong kho</span><strong>{{r.ring_store}} khuyên</strong></div><div class="sm-tone-purple"><span>🎁 Đã thưởng</span><strong>{{r.ring_awarded}} phần</strong></div><div class="sm-tone-blue"><span>Tổng khuyên đang quản lý</span><strong>{{r.ring_total}}</strong></div></div><button type="button" class="btn sm-btn-teal" {{on "click" (fn this.openForm "ring_stock" r)}}>⇄ Nhập / chuyển / giảm khuyên</button>{{else}}<small>Chưa theo dõi tồn vật lý · Đã thưởng {{r.ring_awarded}} phần</small>{{/if}}</details>{{else}}<p>Chưa khai báo loại khuyên.</p>{{/each}}
              <details><summary>☷ Nhật ký khuyên gần nhất</summary>{{#each this.ringHistory key="id" as |r|}}<div class="sm-row"><div><strong>{{r.name}} · {{r.actionLabel}} · {{r.quantity}} khuyên</strong><small>{{r.time}} · ID {{r.actor_id}} · {{r.note}}</small></div><b>Hồ {{r.lake_delta}} · Kho {{r.store_delta}}</b></div>{{else}}<small>Chưa có biến động.</small>{{/each}}</details>
            </section>{{/if}}
            {{/if}}
            {{#if this.settingPond}}
            <section class="sm-panel sm-settings-v045"><div class="sm-title sm481-settings-head"><h2>⚙ Thông tin hồ</h2>{{#unless this.archived}}<button type="button" class="btn sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "configure" null)}}>✎ Chỉnh sửa</button>{{/unless}}</div>
              <div class="sm049-form-banner sm-tone-blue sm481-pond-card"><strong>📍 {{this.data.pond.name}}</strong><small>{{this.data.pond.address}}</small><div class="sm481-stat-grid"><div><small>Tổng số ô câu</small><strong>{{this.profile.seat_count}} ô</strong></div><div><small>Nhắc trước khi hết ca</small><strong>{{this.profile.warning_minutes}} phút</strong></div></div></div>
              <div class="sm-title sm481-settings-head"><h3>🎣 Giá ca câu &amp; nối ca</h3><div class="sm481-head-actions"><button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.openForm "save_plan_group" null)}}>+ Nhóm ca</button><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" (fn this.openForm "save_plan" null)}}>+ Ca câu</button></div></div>
              <div class="sm-toolbar sm481-plan-filters"><input placeholder="Tìm ca câu" value={{this.planQuery}} {{on "input" (fn this.planFilter "planQuery")}} /><select aria-label="Nhóm ca" {{on "change" (fn this.planFilter "planGroupFilter")}}>{{#each this.planGroupFilters as |g|}}<option value={{g.value}} selected={{g.selected}}>{{g.label}}</option>{{/each}}</select><select aria-label="Trạng thái ca" {{on "change" (fn this.planFilter "planStatus")}}><option value="">Tất cả trạng thái</option><option value="active">Đang bán</option><option value="inactive">Ngừng bán</option></select></div>
              {{#each this.groupedPlans key="id" as |g|}}<details class="sm-config-group sm0491-plan-group sm481-plan-group {{g.tone}}" open={{g.initialOpen}}><summary><span class="sm481-group-chevron" aria-hidden="true"></span><strong>{{g.name}}</strong><small>{{g.rows.length}} ca</small></summary><div class="sm-title sm0491-plan-heading"><div class="sm0491-plan-group-actions"><button type="button" class="btn sm-btn-green btn-small" {{on "click" (fn this.openForm "save_plan" g.newPlan)}}>＋ Ca câu</button>{{#if g.id}}<details class="sm0411-menu"><summary aria-label="Quản lý nhóm ca">⋯</summary><div><button type="button" class="btn sm-btn-blue btn-small" {{on "click" (fn this.openForm "save_plan_group" g)}}>✎ Sửa nhóm</button><button type="button" class="btn sm-btn-red btn-small" {{on "click" (fn this.removePlanGroup g)}}>🗑 Xóa nhóm</button><button type="button" class="btn btn-small" {{on "click" (fn this.movePlanGroup g.id -1)}}>↑</button><button type="button" class="btn btn-small" {{on "click" (fn this.movePlanGroup g.id 1)}}>↓</button></div></details>{{/if}}</div></div>{{#each g.rows key="id" as |p|}}<div class="sm-row sm0491-plan-row sm481-plan-row"><span class="sm481-plan-duration">{{p.durationLabel}}</span><div class="sm0491-plan-info"><strong>{{p.name}}</strong><small data-active={{p.active}}>{{if p.active "● Đang bán" "● Ngừng bán"}}</small></div><b class="sm0491-plan-price">{{p.priceLabel}}</b><details class="sm0411-menu"><summary aria-label="Quản lý ca">⋯</summary><div><button type="button" class="btn btn-small sm-btn-blue" disabled={{this.locked}} {{on "click" (fn this.openForm "save_plan" p)}}>✎ Sửa / chuyển nhóm</button><button type="button" class="btn btn-small" disabled={{this.locked}} {{on "click" (fn this.togglePlanSale p)}}>{{if p.active "Tạm ngừng bán" "Mở bán lại"}}</button><button type="button" class="btn btn-small sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.removePlan p)}}>🗑 Xóa</button><button type="button" class="btn btn-small" {{on "click" (fn this.movePlan p.id -1)}}>↑</button><button type="button" class="btn btn-small" {{on "click" (fn this.movePlan p.id 1)}}>↓</button></div></details></div>{{else}}<small>Chưa có ca.</small>{{/each}}</details>{{/each}}<details class="sm024-details sm024-danger"><summary>⚠ Lưu trữ / xóa hồ</summary><div class="sm-toolbar">{{#if this.archived}}<button type="button" class="btn btn-primary" {{on "click" (fn this.openForm "restore_pond" null)}}>Khôi phục hồ</button>{{else}}<button type="button" class="btn sm-btn-amber" {{on "click" (fn this.openForm "archive_pond" null)}}>▦ Lưu trữ hồ</button>{{/if}}<button type="button" class="btn sm-btn-red" {{on "click" this.deleteEmptyPond}}>🗑 Xóa hồ trống</button></div></details>
            </section>
            {{/if}}
          {{else}}
            <section class="sm-panel sm-live-v045 sm-live-events">{{#if this.eventAdminModel}}{{#if this.eventAdminComponent}}<div class="sm430-inline-event"><this.eventAdminComponent @model={{this.eventAdminModel}} @inline={{true}} @onClose={{this.closeEventAdmin}} @onCreated={{this.eventCreated}} /></div>{{/if}}{{/if}}{{#unless this.eventAdminModel}}<div class="sm-title sm481-settings-head"><h2>Giải đấu & sự kiện cùng hồ</h2><div class="sm481-head-actions">{{#if this.isOwner}}{{#if this.integrationReady}}{{#unless this.archived}}{{#if this.eventAdminComponent}}<button type="button" class="btn btn-primary" {{on "click" (fn this.openEventAdmin null)}}>+ Tạo chương trình</button>{{else}}<a class="btn btn-primary" href={{this.managerCreatePath}}>+ Tạo chương trình</a>{{/if}}{{/unless}}{{/if}}<button class="btn" type="button" disabled={{this.locked}} {{on "click" (fn this.loadLiveTrash 1)}}>🗑 Thùng rác</button>{{/if}}</div></div>{{#if this.isOwner}}{{#if this.showLiveTrash}}<section class="sm-panel"><div class="sm-title"><h3>Giải đấu đã xóa</h3><button class="btn" type="button" {{on "click" this.closeLiveTrash}}>Đóng</button></div>{{#each this.liveTrash.items key="id" as |t|}}<div class="sm-row sm481-trash-row"><div><strong>{{t.title}}</strong><small>Đã xóa: {{t.deleted_label}}</small><small>Hạn khôi phục: {{t.purge_label}} · Còn {{t.trash_days_left}} ngày</small></div><button type="button" class="btn sm-btn-green" disabled={{this.locked}} {{on "click" (fn this.restoreLive t)}}>Khôi phục</button></div>{{else}}<p>Thùng rác trống.</p>{{/each}}<div class="sm-toolbar"><button class="btn" type="button" {{on "click" (fn this.loadLiveTrash this.trashPrevious)}}>Trước</button><span>Trang {{this.liveTrash.page}}</span>{{#if this.liveTrash.has_more}}<button class="btn" type="button" {{on "click" (fn this.loadLiveTrash this.trashNext)}}>Sau</button>{{/if}}</div></section>{{/if}}{{/if}}<div class="sm481-event-stats"><div><small>Sắp diễn ra</small><strong>{{this.liveUpcomingCount}}</strong></div><div><small>Đang diễn ra / chờ tổng kết</small><strong>{{this.liveRunningCount}}</strong></div><div><small>Đã kết thúc</small><strong>{{this.liveFinishedCount}}</strong></div></div>
              <div class="sm-toolbar sm-event-filters"><input placeholder="Tìm giải đấu" value={{this.liveQuery}} {{on "input" (fn this.filterLive "liveQuery")}} /><select aria-label="Trạng thái" {{on "change" (fn this.filterLive "liveStatus")}}><option value="">Tất cả</option><option value="open">Mở</option><option value="closed">Đã chốt</option><option value="running">Đang chạy</option><option value="settling">Chờ tổng kết</option><option value="finished">Kết thúc</option><option value="cancelled">Đã hủy</option></select><select aria-label="Thứ tự" {{on "change" (fn this.filterLive "liveSort")}}><option value="new">Mới nhất</option><option value="old">Cũ nhất</option></select></div>
              {{#each this.liveVisible key="id" as |t|}}<article class="sm-config-group sm-event-card" data-state={{t.status}}>
                <div class="sm-event-logo">{{#if t.logoUrl}}<img src={{t.logoUrl}} alt="Logo hồ câu" loading="lazy" />{{else}}<span aria-hidden="true">🏆</span>{{/if}}</div>
                <div class="sm-event-info"><span class="sm-event-state">{{t.stateLabel}}</span><h3>{{t.title}}</h3><small>{{t.pondName}}</small>
                  <div class="sm-event-times"><span>◷ {{t.startLabel}} <strong>{{t.time}}</strong></span><span>◷ {{t.endLabel}} <strong>{{t.endTime}}</strong></span></div>
                  <div class="sm-event-progress"><span>Ô đã đặt <b>{{t.booked_count}} / {{t.capacity}}</b></span><progress aria-label="Số ô đã đặt" value={{t.occupiedProgress}} max={{t.capacity}}></progress></div>
                </div>
                <div class="sm-toolbar sm-event-actions"><button type="button" class="btn sm-btn-gray" {{on "click" (fn this.copyLive t)}}>🔗 Sao chép link</button>{{#if this.eventAdminComponent}}<button type="button" class="btn sm-btn-blue" {{on "click" (fn this.openEventAdmin t.id)}}>⚙ Quản lý giải</button>{{else}}<a class="btn sm-btn-blue" href={{t.path}}>⚙ Điều hành</a>{{/if}}{{#if this.isOwner}}<button type="button" class="btn sm-btn-red" disabled={{this.locked}} {{on "click" (fn this.deleteLive t)}}>🗑 Xóa giải đấu</button>{{/if}}</div>
              </article>{{else}}<div class="sm481-empty"><strong>Chưa có chương trình phù hợp</strong>{{#if this.isOwner}}{{#if this.integrationReady}}{{#unless this.archived}}<a class="btn btn-primary" href={{this.managerCreatePath}}>+ Tạo chương trình</a>{{/unless}}{{/if}}{{/if}}</div>{{/each}}<div class="sm-pager">{{#if this.livePrev}}<button type="button" class="btn" {{on "click" (fn this.pageLive -1)}}>Trước</button>{{/if}}<span>Trang {{this.livePage}} / {{this.livePageCount}}</span>{{#if this.liveNext}}<button type="button" class="btn" {{on "click" (fn this.pageLive 1)}}>Sau</button>{{/if}}</div>{{#unless this.integrationReady}}<p>Cập nhật SORAE TRỰC TIẾP để tạo giải trong Manager.</p>{{/unless}}{{/unless}}
            </section>
          {{/if}}
          {{/if}}
        {{else}}
          <section class="sm-panel"><h2>{{this.data.pond.name}}</h2><p>Hồ đã có trong Sorae. Kích hoạt quản lý hằng ngày để dùng bảng giá và dữ liệu riêng.</p><button type="button" class="btn btn-primary" disabled={{this.locked}} {{on "click" this.activate}}>Kích hoạt quản lý</button><button type="button" class="btn" disabled={{this.locked}} {{on "click" this.deleteEmptyPond}}>Xóa hồ trống</button></section>
        {{/if}}
      {{else}}
        {{#if this.embedded}}<section class="sm-panel">{{#if this.busy}}<p role="status">Đang tải ô câu…</p>{{else}}<p>Không tải được dữ liệu hồ liên kết.</p><button type="button" class="btn" {{on "click" this.retryEmbedded}}>Thử lại</button>{{/if}}</section>{{else}}<section class="sm-panel"><h2>Chọn hồ câu</h2><p>Dùng hồ đã có từ SORAE TRỰC TIẾP hoặc tạo cơ sở mới. Mỗi hồ có dữ liệu quản lý độc lập.</p></section>{{/if}}
      {{/if}}
      {{#if this.unifiedPicker}}<div class="sm-gift-console-overlay"><section class="sm-panel sm-gift-console-dialog sm430-picker" role="dialog" aria-modal="true" aria-label={{if this.lockPicker "Khóa ô câu" "Nhận ô hàng loạt"}}><div class="sm-title"><h2>{{if this.lockPicker "🔒 Khóa ô câu" "Nhận ô hàng loạt"}}</h2><button type="button" class="btn" {{on "click" this.closeUnified}}>×</button></div>{{#if this.error}}<p role="alert" class="sm-error">{{this.error}}</p>{{/if}}{{#if this.pending}}<button type="button" class="btn" disabled={{this.busy}} {{on "click" this.retry}}>Thử lại yêu cầu</button>{{/if}}
      {{#if this.unifiedEventVisible}}{{#if this.lockPicker}}<label>Phạm vi khóa<select {{on "change" (fn this.unifiedField "unifiedEvent")}}>{{#each this.unifiedEventChoices as |o|}}<option value={{o.value}} selected={{o.selected}}>{{o.label}}</option>{{/each}}</select></label>{{else}}<div class="sm431-program-options" aria-label="Chương trình">{{#each this.unifiedEventChoices as |o|}}<button type="button" class="btn {{if o.value "sm432-match" "sm432-normal"}} {{if o.selected "sm432-picked"}}" aria-pressed={{if o.selected "true" "false"}} {{on "click" (fn this.chooseUnifiedEvent o.value)}}>{{o.label}}{{if o.selected " ✓"}}</button>{{/each}}</div>{{/if}}{{/if}}
      {{#unless this.lockPicker}}<div class="sm-toolbar"><input value={{this.unifiedManual}} placeholder="VD: 2, 15, 20-30" {{on "input" (fn this.unifiedField "unifiedManual")}} /><button type="button" class="btn" {{on "click" this.unifiedAdd}}>Chọn ô</button><button type="button" class="btn" {{on "click" this.unifiedSelectAll}}>Tất cả ô trống</button></div>{{/unless}}
      <div class="sm430-rank-bar">{{#each this.unifiedGroups as |g|}}<button type="button" class="btn" aria-pressed={{g.active}} {{on "click" (fn this.unifiedGroup g.i)}}>{{g.label}}</button>{{/each}}</div>
      <div class="sm-seats sm430-picker-grid">{{#each this.unifiedRows key="number" as |s|}}<button type="button" class={{s.css}} disabled={{s.blocked}} aria-pressed={{s.checked}} {{on "click" (fn this.unifiedToggle s.number)}}><strong>{{s.number}}</strong>{{#if s.checked}}<small>{{if this.lockPicker "🔒" "✓"}}</small>{{/if}}</button>{{/each}}</div>
      <div class="sm-title"><strong>{{this.unifiedIds.length}} ô {{if this.lockPicker "khóa" "đã chọn"}}</strong><button type="button" class="btn" {{on "click" this.unifiedClear}}>{{if this.lockPicker "Mở khóa tất cả" "Bỏ chọn tất cả"}}</button></div><div class="sm430-chips">{{#each this.unifiedChips as |n|}}<button type="button" class="btn" {{on "click" (fn this.unifiedToggle n)}}>{{n}} ×</button>{{/each}}{{#if this.unifiedHidden}}<button type="button" class="btn" {{on "click" this.unifiedExpand}}>{{if this.unifiedExpanded "Thu gọn" "Xem thêm"}} ({{this.unifiedHidden}})</button>{{/if}}</div>
      {{#unless this.lockPicker}}{{#if this.unifiedIds.length}}<button type="button" class="btn sm-full sm432-names-toggle" aria-expanded={{this.unifiedNamesOpen}} {{on "click" this.toggleUnifiedNames}}>👥 Nhập tên cần thủ (tùy chọn) · {{this.unifiedNamedCount}}/{{this.unifiedIds.length}} {{if this.unifiedNamesOpen "▴" "▾"}}</button>{{#if this.unifiedNamesOpen}}<div class="sm432-names">{{#each this.unifiedNameRows key="n" as |r|}}<label><strong>Ô {{r.n}}</strong><input type="text" maxlength="120" value={{r.name}} placeholder="Tên cần thủ" {{on "input" (fn this.setUnifiedName r.n)}} /></label>{{/each}}</div>{{/if}}{{/if}}<div class="sm430-inputs"><label>Ngày vào<input type="text" inputmode="numeric" placeholder="DD/MM" maxlength="5" value={{this.unifiedShortDay}} {{on "input" this.unifiedShortChange}} /></label><label>Giờ vào (24h)<input type="text" inputmode="numeric" maxlength="5" placeholder="HH:mm" value={{this.unifiedClock}} {{on "input" (fn this.unifiedField "unifiedClock")}} {{on "blur" this.normalizeUnifiedClock}} /></label><label>Gói ca<select {{on "change" (fn this.unifiedField "unifiedPlan")}}>{{#each this.planChoices as |p|}}<option value={{p.value}}>{{p.label}}</option>{{/each}}</select></label><div><small>Giờ ra dự kiến</small><strong>{{this.unifiedEnd}}</strong></div></div><div class="sm-title"><strong>Tổng giá ca dự kiến</strong><b>{{this.unifiedTotal}}</b></div><small>Không tự thu tiền khi nhận ô.</small>{{/unless}}
      <button type="button" class="btn btn-primary sm-full {{if this.unifiedEvent "sm432-confirm-match"}}" disabled={{unless this.unifiedValid true}} {{on "click" this.saveUnified}}>{{this.unifiedSaveLabel}} · {{this.unifiedIds.length}} ô</button></section></div>{{/if}}
      {{#if this.giftConsoleEvent}}{{#if this.giftConsoleComponent}}<div class="sm-gift-console-overlay"><section class="sm-panel sm-gift-console-dialog" role="dialog" aria-modal="true" aria-label="Quản lý quà giải đấu"><div class="sm-title"><h2>🎁 Quản lý quà giải đấu</h2><button type="button" class="btn" {{on "click" this.closeGiftConsole}}>Đóng</button></div><this.giftConsoleComponent @programId={{this.giftConsoleEvent}} @pondId={{this.pondId}} @visitId={{this.giftConsoleVisit}} /></section></div>{{/if}}{{/if}}
      {{#if this.catchItem}}{{#if this.liveWeighComponent}}<this.liveWeighComponent @item={{this.catchItem}} @managerPondId={{this.pondId}} @initialSeat={{this.selected}} @onlyWeigh={{true}} @finalWeight={{this.finalWeight}} @onWeighClose={{this.closeCatch}} />{{/if}}{{/if}}
    </section>
  </template>

}
