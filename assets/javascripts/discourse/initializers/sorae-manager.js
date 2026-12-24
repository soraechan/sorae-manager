import SoraeManager from "../components/sorae-manager";
import { withPluginApi } from "discourse/lib/plugin-api";

export default {
  name: "sorae-manager",
  initialize(container) {
    const settings = container.lookup("service:site-settings");
    if (!settings.sorae_manager_enabled) {
      return;
    }
    container.register("component:sorae-manager-seat-shared", SoraeManager);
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
