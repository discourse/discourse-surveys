import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { concat, fn } from "@ember/helper";
import { action } from "@ember/object";
import Form from "discourse/components/form";
import { and, not } from "discourse/truth-helpers";
import DButton from "discourse/ui-kit/d-button";
import DReorderableList from "discourse/ui-kit/d-reorderable-list";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";
import { QUESTION_TYPES } from "../../lib/discourse-markdown/survey";
import {
  newQuestion,
  PREVIEW_NAME,
  toPreviewSurvey,
} from "../../lib/survey-draft";
import { writeSurvey } from "../../lib/survey-markup";
import Survey from "../surveys/survey";
import SurveyBuilderQuestion, { focusField } from "./question";
import QuestionPicker from "./question-picker";

const INDEX = "@index";
const questionLabel = (question) =>
  question.text || i18n("discourse_surveys.builder.question");
const TYPES = Object.keys(QUESTION_TYPES);

// The label of the field a problem is on, by the last part of its form path.
const PROBLEM_TITLES = {
  title: "survey_title",
  questions: "questions",
  text: "question",
  type: "answer_type",
  min: "minimum",
  value: "rule.value",
};

function problemTitle(path) {
  const [, choice] = path.match(/choices\.(\d+)$/) ?? [];

  return choice
    ? i18n("discourse_surveys.builder.choice", { number: Number(choice) + 1 })
    : i18n(
        `discourse_surveys.builder.${PROBLEM_TITLES[path.split(".").at(-1)]}`
      );
}

const iconFor = (type) => QUESTION_TYPES[type].icon;

const previewPost = (draft) => ({
  id: "survey-builder",
  surveys: [toPreviewSurvey(draft)],
});

export default class SurveyBuilderEditor extends Component {
  @tracked previewing = false;

  #formApi;

  @action
  togglePreview() {
    this.previewing = !this.previewing;
  }

  @action
  moveQuestion({ proposedToItems }) {
    this.#formApi.removeErrors();
    this.#formApi.set("questions", proposedToItems);
  }

  @action
  removeQuestion(index) {
    const questions = this.#formApi.get("questions");
    this.#formApi.removeErrors();
    this.#formApi.set(
      "questions",
      questions.filter((_, i) => i !== index)
    );
  }

  @action
  async addQuestion(type) {
    const questions = this.#formApi.get("questions");

    await this.#formApi.set("questions", [...questions, newQuestion(type)]);
    focusField(`questions.${questions.length}.text`);
  }

  @action
  registerApi(api) {
    this.#formApi = api;
  }

  @action
  async validate(draft, { addError }) {
    // Some problems sit on a path without a field, which the form never clears.
    this.#formApi.removeErrors();

    const { rejected = [] } = await writeSurvey(draft);

    if (rejected.length) {
      this.previewing = false;
    }

    rejected.forEach(({ path, code }) =>
      addError(path, {
        title: problemTitle(path),
        message: i18n(`discourse_surveys.builder.problems.${code}`),
      })
    );
  }

  @action
  async save(draft) {
    const { markup } = await writeSurvey(draft);

    this.args.model.onSave(markup);
    this.args.onSaved?.();
  }

  <template>
    <Form
      class={{dConcatClass "survey-builder__form" (if @document "--document")}}
      ...attributes
      @data={{@model.draft}}
      @onRegisterApi={{this.registerApi}}
      @onSubmit={{this.save}}
      @validate={{this.validate}}
      as |form draft|
    >
      {{#if @document}}
        <div class="survey-builder__toolbar">
          <span>{{i18n "discourse_surveys.builder.title"}}</span>
          <DButton
            class="btn-default btn-small survey-builder__toggle-preview"
            @action={{this.togglePreview}}
            @icon={{if this.previewing "pencil" "far-eye"}}
            @label={{if
              this.previewing
              "discourse_surveys.builder.edit"
              "discourse_surveys.builder.preview.title"
            }}
          />
        </div>
      {{/if}}

      <div class="survey-builder__editor" hidden={{this.previewing}}>
        <form.Field
          @format="full"
          @name="title"
          @title={{i18n "discourse_surveys.builder.survey_title"}}
          @type="input"
          as |field|
        >
          <field.Control />
        </form.Field>

        {{#if @document}}
          <DReorderableList
            class="survey-builder__questions"
            @items={{draft.questions}}
            @key={{INDEX}}
            @label={{questionLabel}}
            @onMove={{this.moveQuestion}}
          >
            <:row as |question row|>
              {{#let (concat "questions." row.index) as |path|}}
                <form.Object @name={{path}} as |fields|>
                  <SurveyBuilderQuestion
                    @document={{true}}
                    @fields={{fields}}
                    @form={{form}}
                    @index={{row.index}}
                    @onRemove={{fn this.removeQuestion row.index}}
                    @path={{path}}
                    @question={{question}}
                    @siblings={{draft.questions}}
                    @siblingsPath="questions"
                  />
                </form.Object>
              {{/let}}
            </:row>
          </DReorderableList>

          <QuestionPicker @onAdd={{this.addQuestion}} />
        {{else}}
          <form.Collection
            class="survey-builder__questions"
            @name="questions"
            as |fields index question|
          >
            <SurveyBuilderQuestion
              @fields={{fields}}
              @form={{form}}
              @index={{index}}
              @onRemove={{fn fields.remove index}}
              @path={{concat "questions." index}}
              @question={{question}}
              @siblings={{draft.questions}}
              @siblingsPath="questions"
            />
          </form.Collection>

          <div class="survey-builder__add">
            <span class="survey-builder__add-label">
              {{i18n
                (if
                  draft.questions.length
                  "discourse_surveys.builder.add_question"
                  "discourse_surveys.builder.first_question"
                )
              }}
            </span>

            {{#each TYPES as |type|}}
              <DButton
                class="btn-default btn-small survey-builder__add-type"
                data-question-type={{type}}
                @action={{fn this.addQuestion type}}
                @icon={{iconFor type}}
                @label={{concat "discourse_surveys.builder.types." type}}
              />
            {{/each}}
          </div>
        {{/if}}
      </div>

      <div
        class="survey-builder__preview"
        hidden={{and @document (not this.previewing)}}
      >
        <div class="survey-builder__preview-header">
          {{dIcon "far-eye"}}
          <span class="survey-builder__preview-title">
            {{i18n "discourse_surveys.builder.preview.title"}}
          </span>
          <span class="survey-builder__preview-hint">
            {{i18n "discourse_surveys.builder.preview.hint"}}
          </span>
        </div>

        {{#if draft.questions.length}}
          <div class="cooked">
            <div class="survey">
              <Survey
                @post={{previewPost draft}}
                @preview={{true}}
                @surveyName={{PREVIEW_NAME}}
              />
            </div>
          </div>
        {{else}}
          <p class="survey-builder__preview-empty">
            {{i18n "discourse_surveys.builder.preview.empty"}}
          </p>
        {{/if}}
      </div>
    </Form>
  </template>
}

export const SurveyBuilderSave = <template>
  <DButton
    class="btn-primary survey-builder__save"
    form={{@formId}}
    @label={{if
      @isNew
      "discourse_surveys.builder.insert"
      "discourse_surveys.builder.update"
    }}
    @type="submit"
  />
</template>;
