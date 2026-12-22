import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action, set } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import discourseDebounce from "discourse/lib/debounce";
import { INPUT_DELAY } from "discourse/lib/environment";
import { i18n } from "discourse-i18n";
import AdminSurveyResponse from "discourse/plugins/discourse-surveys/admin/components/modal/admin-survey-response";

function choicesFor(field) {
  switch (field.type) {
    case "star":
      return ["1", "2", "3", "4", "5"].map((rating) => ({
        value: rating,
        label: i18n("discourse_surveys.admin.star_rating", { rating }),
      }));
    case "thumbs":
      return [
        { value: "+1", label: i18n("discourse_surveys.admin.thumbs_up") },
        { value: "-1", label: i18n("discourse_surveys.admin.thumbs_down") },
      ];
    default:
      return field.options.map(({ id, text }) => ({
        value: String(id),
        label: text,
      }));
  }
}

export default class DiscourseSurveysExportShowController extends Controller {
  @service modal;

  // Sent to the server as is, and named like the page's query params.
  @tracked filters = {};
  @tracked loading = false;

  get questionDropdowns() {
    const dropdowns = this.model.fields
      .map((field) => [field, choicesFor(field)])
      .filter(([, choices]) => choices.length)
      .map(([field, choices]) => [
        `question_${field.id}`,
        [{ value: "all", label: field.question_text }, ...choices],
      ]);
    return dropdowns.length ? Object.fromEntries(dropdowns) : null;
  }

  get questionQueryParams() {
    const names = Object.keys(this.questionDropdowns ?? {});
    return Object.fromEntries(names.map((name) => [name, name]));
  }

  get isFiltered() {
    return Object.values(this.filters).some(Boolean);
  }

  get canLoadMore() {
    return !!this.model.load_more_responses;
  }

  @action
  onUsernameChange(event) {
    this.filters = { ...this.filters, username: event.target.value };
    // stops loadMore from fetching with the old filters before the refresh
    this.loading = true;
    discourseDebounce(this, this.#refresh, INPUT_DELAY);
  }

  @action
  onQuestionChange(name, value) {
    this.filters = { ...this.filters, [name]: value === "all" ? null : value };
    this.#refresh();
  }

  @action
  onResetFilters() {
    this.filters = {};
    this.#refresh();
  }

  @action
  openResponse(response) {
    this.modal.show(AdminSurveyResponse, {
      model: { response, fields: this.model.fields },
    });
  }

  #refresh() {
    return this.#load(
      `/admin/plugins/discourse-surveys/surveys/${this.model.survey.id}/responses`,
      { data: this.filters }
    );
  }

  @action
  loadMore() {
    if (!this.loading && this.canLoadMore) {
      return this.#load(
        this.model.load_more_responses,
        {},
        this.model.responses
      );
    }
  }

  async #load(url, options, previousResponses = []) {
    const { filters } = this;
    this.loading = true;

    try {
      const result = await ajax(url, options);
      // the filters may have changed while this request was running
      if (this.filters === filters) {
        set(this, "model", {
          ...result,
          responses: [...previousResponses, ...result.responses],
        });
      }
    } catch (error) {
      popupAjaxError(error);
    } finally {
      if (this.filters === filters) {
        this.loading = false;
      }
    }
  }
}
