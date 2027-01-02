import SoraeManager from "../components/sorae-manager";
import { withPluginApi } from "discourse/lib/plugin-api";

export default {
  name: "sorae-manager",
  initialize(container) {
    const settings = container.lookup("service:site-settings");
    if (!settings.sorae_manager_enabled) {
      return;
    }
    // Discourse passes a lookup-only container to this initializer.
    // Share only the component class, never user data, without registering it in Ember.
    globalThis[Symbol.for("vn.sorae.manager.unified")] = true;
    globalThis[Symbol.for("vn.sorae.component.sorae-manager-seat-shared")] = SoraeManager;
    withPluginApi("1.2.0", (api) => {
      const user = api.getCurrentUser();
      if (user?.sorae_manager_allowed && typeof api.addCommunitySectionLink === "function") {
        api.addCommunitySectionLink({
          name: "sorae-manager",
          route: "sorae-manager",
          title: "Quản lý hồ câu",
          text: "Quản lý hồ câu",
          icon: "store",
        });
      }
    });
  },
};
