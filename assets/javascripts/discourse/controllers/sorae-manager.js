import Controller from "@ember/controller";
import { tracked } from "@glimmer/tracking";
export default class SoraeManagerController extends Controller {
  queryParams = ["pond_id","seat","program_id","tab","expense_ref","expense_name","expense_category"];
  @tracked pond_id=null;
  @tracked seat=null;
  @tracked program_id=null;
  @tracked tab=null;
  @tracked expense_ref=null;
  @tracked expense_name=null;
  @tracked expense_category=null;
}
