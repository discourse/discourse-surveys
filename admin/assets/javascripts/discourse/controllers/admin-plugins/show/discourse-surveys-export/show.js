import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action, set } from "@ember/object";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import exportSurveyCsv from "discourse/plugins/discourse-surveys/admin/lib/export-survey-csv";

export default class DiscourseSurveysExportShowController extends Controller {
  @tracked loading = false;

  get canLoadMore() {
    return !!this.model.load_more_responses;
  }

  @action
  exportCsv() {
    exportSurveyCsv(this.model.survey.id);
  }

  @action
  async loadMore() {
    if (this.loading || !this.canLoadMore) {
      return;
    }

    this.loading = true;

    try {
      const result = await ajax(this.model.load_more_responses);
      set(this, "model", {
        ...result,
        responses: [...this.model.responses, ...result.responses],
      });
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.loading = false;
    }
  }
}
