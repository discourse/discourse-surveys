import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class DiscourseSurveysExportShow extends DiscourseRoute {
  model(params) {
    return ajax(
      `/admin/plugins/discourse-surveys/surveys/${params.id}/responses`
    );
  }
}
