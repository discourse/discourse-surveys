import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class DiscourseSurveysExportShow extends DiscourseRoute {
  queryParams = {
    respondent: { refreshModel: true, replace: true },
    filters: { refreshModel: true },
  };

  model({ id, respondent, filters }) {
    return ajax(`/admin/plugins/discourse-surveys/surveys/${id}/responses`, {
      data: { respondent, filters },
    });
  }

  resetController(controller, isExiting) {
    if (isExiting) {
      controller.setProperties({ respondent: null, filters: null });
    }
  }
}
