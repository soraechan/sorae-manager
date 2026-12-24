import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SoraeManagerRoute extends DiscourseRoute {
  model() {
    return ajax("/quan-ly-ho-cau/list.json");
  }
}
