import { concat } from "@ember/helper";
import { trustHTML } from "@ember/template";
import concatClass from "discourse/helpers/concat-class";
import icon from "discourse/helpers/d-icon";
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

const GROUP_FIELDS = new Set(["radio", "checkbox", "star", "thumbs"]);
const isGroup = (name) => GROUP_FIELDS.has(name);

const UNKNOWN = {
  name: "unknown",
  component: <template>Unknown field type</template>,
};

const FIELDS = Object.fromEntries(
  Object.entries(QUESTION_TYPES).map(([name, { responseType }]) => [
    responseType,
    { name, component: COMPONENTS[name] },
  ])
);

const configFor = (field) => FIELDS[field.response_type] ?? UNKNOWN;

<template>
  {{#let
    (if @invalid (concat "survey-error-" @postId "-" @field.digest))
    as |errorId|
  }}
    <div
      class={{concatClass
        "survey-field"
        @field.field_class
        (if @invalid "--invalid")
      }}
      data-survey-field-id={{@field.digest}}
      tabindex={{if @invalid "-1"}}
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
        {{#if (isGroup fieldConfig.name)}}
          <div
            aria-describedby={{errorId}}
            aria-invalid={{if @invalid "true"}}
            aria-labelledby="survey-question-{{@postId}}-{{@field.digest}}"
            class="field-{{fieldConfig.name}}"
            role="group"
          >
            <fieldConfig.component
              @errorId={{errorId}}
              @field={{@field}}
              @invalid={{@invalid}}
              @postId={{@postId}}
              @response={{@response}}
              @toggleOption={{@toggleOption}}
              @toggleValue={{@toggleValue}}
            />
          </div>
        {{else}}
          <div class="field-{{fieldConfig.name}}">
            <fieldConfig.component
              @errorId={{errorId}}
              @field={{@field}}
              @invalid={{@invalid}}
              @postId={{@postId}}
              @response={{@response}}
              @toggleOption={{@toggleOption}}
              @toggleValue={{@toggleValue}}
            />
          </div>
        {{/if}}
      {{/let}}

      {{#if @invalid}}
        <p class="survey-field__error" id={{errorId}} role="alert">
          {{icon "triangle-exclamation"}}
          <span>{{i18n "discourse_surveys.field_required_error"}}</span>
        </p>
      {{/if}}
    </div>
  {{/let}}
</template>
