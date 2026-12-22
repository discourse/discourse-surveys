import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class DiscourseSurveysExportShow extends DiscourseRoute {
  model({ id }, transition) {
    return ajax(`/admin/plugins/discourse-surveys/surveys/${id}/responses`, {
      data: transition.to.queryParams,
    });
  }

  setupController(controller, model, transition) {
    super.setupController(...arguments);
    controller.filters = transition.to.queryParams;
    controller.loading = false;
  }
}
