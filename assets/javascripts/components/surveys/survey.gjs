import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { trackedObject, trackedSet } from "@ember/reactive/collections";
import { service } from "@ember/service";
import { modifier } from "ember-modifier";
import DButton from "discourse/components/d-button";
import concatClass from "discourse/helpers/concat-class";
import icon from "discourse/helpers/d-icon";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { not } from "discourse/truth-helpers";
import { i18n } from "discourse-i18n";
import { SHOW_IF } from "../../lib/discourse-markdown/survey";
import SurveyField from "./field";

const setHas = (set, value) => set.has(value);

export default class Survey extends Component {
  @service currentUser;

  @tracked loading = false;
  @tracked submitted = false;

  response = trackedObject();
  invalidFields = trackedSet();
  registerContainer = modifier((element) => {
    this.#fieldsContainer = element;
    return () => {
      this.#fieldsContainer = null;
    };
  });

  #fieldsContainer;

  get visibleFields() {
    const answers = new Map();
    return this.survey.fields.filter((field) => {
      if (field.show_if) {
        const [key, operator, threshold] = field.show_if.split(":");
        const compare = SHOW_IF[operator];
        if (
          !compare ||
          !answers.has(key) ||
          !compare(answers.get(key), Number(threshold))
        ) {
          return false;
        }
      }
      const value = this.response[field.digest];
      if (field.question_key && value != null) {
        const numeric = Number(value);
        if (Number.isFinite(numeric)) {
          answers.set(field.question_key, numeric);
        }
      }
      return true;
    });
  }

  get survey() {
    return this.args.post.surveys?.find((s) => s.name === this.args.surveyName);
  }

  get hasInvalidNumber() {
    return Object.values(this.response).includes(null);
  }

  get submitDisabled() {
    return this.loading || this.args.preview || this.hasInvalidNumber;
  }

  get missingRequiredFields() {
    return this.visibleFields.filter(
      (field) =>
        field.response_required && !Object.hasOwn(this.response, field.digest)
    );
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

    if (Object.hasOwn(response, optionInfo.fieldId)) {
      this.invalidFields.delete(optionInfo.fieldId);
    }
  }

  @action
  toggleValue(fieldInfo) {
    if (!this.currentUser) {
      return this.args.showLogin();
    }

    const response = this.response;
    // delete empty or whitespace-only string
    if (typeof fieldInfo.value === "string" && fieldInfo.value.trim() === "") {
      delete response[fieldInfo.fieldId];
    } else {
      response[fieldInfo.fieldId] = fieldInfo.value;
      if (fieldInfo.value !== null) {
        this.invalidFields.delete(fieldInfo.fieldId);
      }
    }

    const visible = new Set(this.visibleFields.map((field) => field.digest));
    for (const digest of Object.keys(response)) {
      if (!visible.has(digest)) {
        delete response[digest];
      }
    }
    for (const digest of [...this.invalidFields]) {
      if (!visible.has(digest)) {
        this.invalidFields.delete(digest);
      }
    }
  }

  @action
  submitResponse() {
    if (this.submitDisabled) {
      return;
    }
    if (!this.currentUser) {
      return this.args.showLogin();
    }

    const missing = this.missingRequiredFields;
    if (missing.length > 0) {
      this.invalidFields.clear();
      for (const field of missing) {
        this.invalidFields.add(field.digest);
      }
      const firstField = this.#fieldsContainer?.querySelector(
        `[data-survey-field-id="${CSS.escape(missing[0].digest)}"]`
      );
      firstField?.scrollIntoView({ behavior: "smooth", block: "center" });
      const control = firstField?.querySelector(
        'textarea, select, input[type="number"]'
      );
      if (control) {
        control.focus({ preventScroll: true });
      } else {
        firstField?.focus({ preventScroll: true });
      }
      return;
    }

    this.invalidFields.clear();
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

      <div class="survey-fields-container" {{this.registerContainer}}>
        {{#each this.visibleFields as |field|}}
          <SurveyField
            @field={{field}}
            @invalid={{setHas this.invalidFields field.digest}}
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
            (if this.submitDisabled "btn-default" "btn-primary")
          }}
          @label="discourse_surveys.submit_response.label"
          @title="discourse_surveys.submit_response.title"
          disabled={{this.submitDisabled}}
          @action={{this.submitResponse}}
        />
      </div>
    {{/if}}
  </template>
}
