import { trustHTML } from "@ember/template";
import concatClass from "discourse/helpers/concat-class";
import { i18n } from "discourse-i18n";
import { QUESTION_TYPES } from "../../lib/discourse-markdown/survey";
import SurveyDropdown from "./fields/dropdown";
import SurveyNumber from "./fields/number";
import SurveyOptions from "./fields/options";
import SurveyStar from "./fields/star";
import SurveyTextarea from "./fields/textarea";
import SurveyThumbs from "./fields/thumbs";

const COMPONENTS = {
  radio: SurveyOptions,
  checkbox: SurveyOptions,
  number: SurveyNumber,
  textarea: SurveyTextarea,
  star: SurveyStar,
  thumbs: SurveyThumbs,
  dropdown: SurveyDropdown,
};

const UNKNOWN = {
  name: "unknown",
  component: <template>Unknown field type</template>,
};

function configFor(field) {
  const name = Object.keys(QUESTION_TYPES).find(
    (type) => QUESTION_TYPES[type].responseType === field.response_type
  );

  return name ? { name, component: COMPONENTS[name] } : UNKNOWN;
}

<template>
  <div
    class={{concatClass "survey-field" @field.field_class}}
    data-survey-field-id={{@field.digest}}
  >
    <span
      class="field-question"
      id="survey-question-{{@postId}}-{{@field.digest}}"
    >
      <span>{{trustHTML @field.question}}</span>
      {{#if @field.response_required}}
        <span class="field-question__required" aria-hidden="true">*</span>
        <span class="sr-only">
          {{i18n "discourse_surveys.field_required"}}
        </span>
      {{/if}}
    </span>

    {{#let (configFor @field) as |fieldConfig|}}
      <div class="field-{{fieldConfig.name}}">
        <fieldConfig.component
          @postId={{@postId}}
          @field={{@field}}
          @toggleValue={{@toggleValue}}
          @toggleOption={{@toggleOption}}
          @response={{@response}}
        />
      </div>
    {{/let}}
  </div>
</template>
