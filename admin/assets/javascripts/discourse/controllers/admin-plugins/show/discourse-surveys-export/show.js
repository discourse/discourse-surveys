import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action, set } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import discourseDebounce from "discourse/lib/debounce";
import { INPUT_DELAY } from "discourse/lib/environment";
import AdminSurveyResponse from "discourse/plugins/discourse-surveys/admin/components/modal/admin-survey-response";
import exportSurveyCsv from "discourse/plugins/discourse-surveys/admin/lib/export-survey-csv";

export default class DiscourseSurveysExportShowController extends Controller {
  @service modal;

  @tracked filters = null;
  @tracked loading = false;
  @tracked respondent = null;

  queryParams = ["respondent", "filters"];

  get canLoadMore() {
    return !!this.model.load_more_responses;
  }

  get answerFilters() {
    return this.filters ? JSON.parse(this.filters) : {};
  }

  get isFiltered() {
    return !!(this.respondent || this.filters);
  }

  @action
  searchRespondents(event) {
    discourseDebounce(
      this,
      this.setRespondent,
      event.target.value,
      INPUT_DELAY
    );
  }

  @action
  setRespondent(value) {
    this.respondent = value || null;
  }

  @action
  clearRespondent() {
    this.setRespondent(null);
  }

  @action
  setFilters(filters) {
    this.filters = Object.keys(filters).length ? JSON.stringify(filters) : null;
  }

  @action
  clearFilters() {
    this.respondent = null;
    this.filters = null;
  }

  @action
  openResponse(response) {
    this.modal.show(AdminSurveyResponse, {
      model: { response, fields: this.model.fields },
    });
  }

  @action
  exportAll(closeMenu) {
    exportSurveyCsv(this.model.survey.id);
    closeMenu();
  }

  @action
  exportMatching(closeMenu) {
    const params = {};
    if (this.respondent) {
      params.respondent = this.respondent;
    }
    if (this.filters) {
      params.filters = this.filters;
    }
    exportSurveyCsv(this.model.survey.id, params);
    closeMenu();
  }

  @action
  async loadMore() {
    if (this.loading || !this.canLoadMore) {
      return;
    }

    const { model } = this;
    this.loading = true;

    try {
      const result = await ajax(model.load_more_responses);
      // the filters may have changed while this page was loading
      if (this.model === model) {
        set(this, "model", {
          ...result,
          responses: [...model.responses, ...result.responses],
        });
      }
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.loading = false;
    }
  }
}
