import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { trackedObject } from "@ember/reactive/collections";
import { service } from "@ember/service";
import DButton from "discourse/components/d-button";
import concatClass from "discourse/helpers/concat-class";
import icon from "discourse/helpers/d-icon";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { not } from "discourse/truth-helpers";
import { i18n } from "discourse-i18n";
import SurveyField from "./field";

const comparisons = {
  lt: (answer, threshold) => answer < threshold,
  lte: (answer, threshold) => answer <= threshold,
  eq: (answer, threshold) => answer === threshold,
  gte: (answer, threshold) => answer >= threshold,
  gt: (answer, threshold) => answer > threshold,
};

export default class Survey extends Component {
  @service currentUser;

  @tracked loading = false;
  @tracked submitted = false;

  response = trackedObject();

  get visibleFields() {
    const answers = new Map();
    return this.survey.fields.filter((field) => {
      if (field.show_if) {
        const [key, operator, threshold] = field.show_if.split(":");
        if (
          !answers.has(key) ||
          !comparisons[operator](answers.get(key), Number(threshold))
        ) {
          return false;
        }
      }
      const value = this.response[field.digest];
      if (field.question_key && value != null) {
        answers.set(field.question_key, Number(value));
      }
      return true;
    });
  }

  get survey() {
    return this.args.post.surveys?.find((s) => s.name === this.args.surveyName);
  }

  get canSubmitResponse() {
    if (this.loading || Object.values(this.response).includes(null)) {
      return false;
    }

    const requiredFields = [];
    this.visibleFields.map((field) => {
      if (field.response_required) {
        requiredFields.push(field.digest);
      }
    });

    const respondedFields = Object.keys(this.response);
    return requiredFields.every((i) => respondedFields.includes(i));
  }

  @action
  toggleOption(optionInfo) {
    if (!this.currentUser) {
      return this.args.showLogin();
    }

    const response = this.response;

    if (
      typeof response[optionInfo.fieldId] !== "undefined" &&
      response[optionInfo.fieldId] instanceof Array
    ) {
      if (optionInfo.isMultiple) {
        const chosenIdx = response[optionInfo.fieldId].indexOf(
          optionInfo.option.digest
        );
        if (chosenIdx !== -1) {
          const updated = [...response[optionInfo.fieldId]];
          updated.splice(chosenIdx, 1);
          response[optionInfo.fieldId] = updated;
        } else {
          response[optionInfo.fieldId] = [
            ...response[optionInfo.fieldId],
            optionInfo.option.digest,
          ];
        }
        // delete empty array
        if (response[optionInfo.fieldId].length === 0) {
          delete response[optionInfo.fieldId];
        }
      } else {
        response[optionInfo.fieldId] = [optionInfo.option.digest];
      }
    } else {
      response[optionInfo.fieldId] = [optionInfo.option.digest];
    }
  }

  @action
  toggleValue(fieldInfo) {
    if (!this.currentUser) {
      return this.args.showLogin();
    }

    const response = this.response;
    // delete empty string
    if (fieldInfo.value === "") {
      delete response[fieldInfo.fieldId];
    } else {
      response[fieldInfo.fieldId] = fieldInfo.value;
    }

    const visible = new Set(this.visibleFields.map((field) => field.digest));
    for (const digest of Object.keys(response)) {
      if (!visible.has(digest)) {
        delete response[digest];
      }
    }
  }

  @action
  submitResponse() {
    if (!this.canSubmitResponse) {
      return;
    }
    if (!this.currentUser) {
      return this.args.showLogin();
    }

    this.loading = true;

    return ajax("/surveys/submit-response", {
      type: "PUT",
      data: {
        post_id: this.args.post.id,
        survey_name: this.survey.name,
        response: this.response,
      },
    })
      .then(() => {
        this.submitted = true;
      })
      .catch(popupAjaxError)
      .finally(() => {
        this.loading = false;
      });
  }

  <template>
    {{#if (not this.survey)}}
      Error: Survey not found
    {{else if this.submitted}}
      <span class="survey-submitted">
        {{icon "far-circle-check"}}
        <span>{{i18n "discourse_surveys.user_responded"}}</span>
      </span>
    {{else if this.survey.user_responded}}
      <span class="survey-submitted">
        {{icon "far-circle-check"}}
        <span>{{i18n "discourse_surveys.user_responded"}}</span>
      </span>
    {{else}}
      {{#if this.survey.title}}
        <div class="survey-title">
          <p>{{this.survey.title}}</p>
        </div>
      {{/if}}

      <div class="survey-fields-container">
        {{#each this.visibleFields as |field|}}
          <SurveyField
            @field={{field}}
            @response={{this.response}}
            @postId={{@post.id}}
            @toggleOption={{this.toggleOption}}
            @toggleValue={{this.toggleValue}}
          />
        {{/each}}
      </div>

      <div class="survey-buttons">
        <DButton
          class={{concatClass
            "submit-response"
            (if this.canSubmitResponse "btn-primary" "btn-default")
          }}
          @label="discourse_surveys.submit_response.label"
          @title="discourse_surveys.submit_response.title"
          disabled={{not this.canSubmitResponse}}
          @action={{this.submitResponse}}
        />
      </div>
    {{/if}}
  </template>
}
