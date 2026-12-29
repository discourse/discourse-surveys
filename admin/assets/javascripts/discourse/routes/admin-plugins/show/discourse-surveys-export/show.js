import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class DiscourseSurveysExportShow extends DiscourseRoute {
  model({ id }) {
    return ajax(`/admin/plugins/discourse-surveys/surveys/${id}/responses`);
  }

  setupController(controller) {
    super.setupController(...arguments);
    controller.loading = false;
  }
}
