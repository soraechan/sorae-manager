// API money may be a JSON number or a decimal string. Missing/invalid values
// are deliberately not presented as zero on the billing summary.
export const billingAmount = (v) => {
  if (typeof v !== "number" && (typeof v !== "string" || !/^[+-]?\d+(?:\.\d+)?(?:e[+-]?\d+)?$/i.test(v.trim()))) return null;
  const n = Number(v);
  return Number.isFinite(n) && Math.abs(n) <= Number.MAX_SAFE_INTEGER ? n : null;
};
export const billingTotal = (a, b) => {
  const x = billingAmount(a), y = billingAmount(b);
  return x === null || y === null ? null : billingAmount(x + y);
};
export const billingMoney = (v) => {
  const n = billingAmount(v);
  return n === null ? "Chưa xác định" : money(n);
};
export const money = (v) => Number(v || 0).toLocaleString("en-US", { maximumFractionDigits: 0 }) + "đ";
export const localDate = (date = new Date()) => {
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-CA", {timeZone:"Asia/Ho_Chi_Minh",year:"numeric",month:"2-digit",day:"2-digit"}).formatToParts(date).map(p=>[p.type,p.value]));
  return parts.year+"-"+parts.month+"-"+parts.day;
};
export const clock = (date) => date ? new Intl.DateTimeFormat("vi-VN", {
  timeZone: "Asia/Ho_Chi_Minh", hour: "2-digit", minute: "2-digit", hourCycle: "h23"
}).format(new Date(date)) : "—";
export const stamp = (date) => date ? new Intl.DateTimeFormat("vi-VN", {
  timeZone: "Asia/Ho_Chi_Minh", day: "2-digit", month: "2-digit", year: "numeric",
  hour: "2-digit", minute: "2-digit", hourCycle: "h23"
}).format(new Date(date)) : "—";
export const minutesLeft = (end, now) => Math.ceil((new Date(end).getTime() - now) / 60000);
export const duration = (minutes) => { const m=Math.max(0,Math.floor(minutes)); return m>=60?Math.floor(m/60)+"h"+(m%60?" "+String(m%60).padStart(2,"0")+"p":""):m+"p"; };
export const formField = (name, label, type="text", options=null, extra={}) => ({name,label,type,options,...extra});
export function seatRows(data, now) {
  const visits = new Map(data.visits.map(v => [v.seat,v]));
  const bookings = new Map(data.bookings.map(b => [b.seat,b]));
  return Array.from({length:data.profile.seat_count}, (_,i) => {
    const number=i+1, visit=visits.get(number), booking=bookings.get(number);
    const left=visit?minutesLeft(visit.ends_at,now):null;
    const state=visit?(left<=0?"late":left<=data.profile.warning_minutes?"ending":"occupied"):booking?"reserved":"free";
    return {number, visit, booking, state, time:visit?(left>0?duration(left):left<0?"+"+duration(-left):"Hết ca"):booking?clock(booking.arrival_at):"",
      label:"Ô "+number+" – "+({late:"Hết ca",ending:"Sắp hết ca",occupied:"Đang câu",reserved:"Đặt trước",free:"Trống"}[state])};
  });
}
export function activeCatalog(data) {
  const active=new Set(data.categories.filter(c=>c.active).map(c=>c.id));
  return data.products.filter(p=>p.active&&active.has(p.category_id));
}
export function makeRequest(operation, payload, revision, key) {
  return {operation, payload:JSON.stringify(payload), revision, request_key:key};
}
