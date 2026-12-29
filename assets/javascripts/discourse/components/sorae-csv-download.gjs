import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { on } from "@ember/modifier";

export default class SoraeCsvDownload extends Component {
  @tracked busy = false;
  @tracked url = null;
  @tracked name = "";
  @tracked error = "";
  @tracked shareable = false;
  source = null;
  file = null;
  sequence = 0;
  get ready() { return !!this.url && this.source === this.args.path; }
  clear() {
    if (this.url) URL.revokeObjectURL(this.url);
    this.url = null; this.file = null; this.shareable = false; this.source = null;
  }
  willDestroy() { super.willDestroy(); this.sequence++; this.clear(); }
  @action async download() {
    if (this.busy) return;
    const seq = ++this.sequence, source = this.args.path;
    this.clear(); this.error = ""; this.busy = true;
    try {
      const path = new URL(source, window.location.origin);
      if (path.origin !== window.location.origin) throw new Error("origin");
      const response = await fetch(path.href, {credentials:"same-origin", cache:"no-store", headers:{"Accept":"text/csv"}});
      if (!response.ok || !/^(text\/csv|application\/csv)(?:;|$)/i.test(response.headers.get("content-type") || "")) throw new Error("response");
      const blob = await response.blob();
      if (seq !== this.sequence || this.isDestroying || source !== this.args.path) return;
      const filename = response.headers.get("content-disposition")?.match(/filename="?([a-z0-9_.-]+\.csv)"?/i)?.[1];
      this.name = filename || this.args.filename || "sorae.csv";
      this.source = source;
      this.url = URL.createObjectURL(blob);
      if (typeof File === "function") {
        this.file = new File([blob], this.name, {type:"text/csv"});
        this.shareable = !!navigator.share && !!navigator.canShare?.({files:[this.file]});
      }
      const link = document.createElement("a");
      link.href = this.url; link.download = this.name; link.rel = "noopener";
      document.body.appendChild(link); link.click(); link.remove();
    } catch {
      if (seq === this.sequence && !this.isDestroying) this.error = "Không tải được CSV. Kiểm tra kết nối và quyền truy cập rồi thử lại.";
    } finally {
      if (seq === this.sequence && !this.isDestroying) this.busy = false;
    }
  }
  @action async share() {
    if (!this.ready || !this.file || !this.shareable) return;
    try { await navigator.share({files:[this.file]}); }
    catch (e) { if (e?.name !== "AbortError") this.error = "Không chia sẻ được. Hãy chọn Lưu CSV."; }
  }
  <template>
    <div class="sm0412-csv">
      <button type="button" class="btn sm-btn-teal" disabled={{this.busy}} {{on "click" this.download}}>{{if this.busy "Đang xuất…" @label}}</button>
      {{#if this.ready}}
        <a class="btn" href={{this.url}} download={{this.name}} target="_blank" rel="noopener noreferrer">Lưu CSV</a>
        {{#if this.shareable}}<button type="button" class="btn" {{on "click" this.share}}>Chia sẻ / Lưu tệp</button>{{/if}}
      {{/if}}
      {{#if this.error}}<small role="alert">{{this.error}}</small>{{/if}}
    </div>
  </template>
}
