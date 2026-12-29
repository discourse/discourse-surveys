import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action, set } from "@ember/object";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import getURL from "discourse/lib/get-url";
import DiscourseURL from "discourse/lib/url";

export default class DiscourseSurveysExportShowController extends Controller {
  @tracked loading = false;

  get canLoadMore() {
    return !!this.model.load_more_responses;
  }

  @action
  exportCsv() {
    try {
      window.open(
        getURL(
          `/admin/plugins/discourse-surveys/surveys/${this.model.survey.id}/export-csv`
        ),
        "_blank"
      );
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  viewTopic() {
    DiscourseURL.routeTo(`/t/${this.model.survey.topic_id}`);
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
