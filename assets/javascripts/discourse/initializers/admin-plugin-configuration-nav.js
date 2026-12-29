import { withPluginApi } from "discourse/lib/plugin-api";
import SurveysAdminPluginActions from "../components/surveys-admin-plugin-actions";

export default {
  name: "discourse-surveys-admin-plugin-configuration-nav",

  initialize(container) {
    const currentUser = container.lookup("service:current-user");
    if (!currentUser?.admin) {
      return;
    }

    withPluginApi((api) => {
      api.addAdminPluginConfigurationNav("discourse-surveys", [
        {
          label: "discourse_surveys.admin.export_tab",
          route: "adminPlugins.show.discourse-surveys-export",
        },
      ]);

      api.registerPluginHeaderActionComponent(
        "discourse-surveys",
        SurveysAdminPluginActions
      );
    });
  },
};
