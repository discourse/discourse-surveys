import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { concat, fn, uniqueId } from "@ember/helper";
import { action } from "@ember/object";
import { service } from "@ember/service";
import Form from "discourse/components/form";
import { not, or } from "discourse/truth-helpers";
import DButton from "discourse/ui-kit/d-button";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import dOnResize from "discourse/ui-kit/modifiers/d-on-resize";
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

const TYPES = Object.keys(QUESTION_TYPES);

// The label of the field a problem is on, by the last part of its form path.
const PROBLEM_TITLES = {
  title: "survey_title",
  questions: "questions",
  text: "question",
  type: "answer_type",
  min: "minimum",
  required: "required",
  value: "rule.value",
};

function problemTitle(path) {
  const [, choice] = path.match(/choices\.(\d+)$/) ?? [];

  return choice
    ? i18n("discourse_surveys.builder.choice", { number: Number(choice) + 1 })
    : i18n(
        `discourse_surveys.builder.${PROBLEM_TITLES[path.split(".").at(-1)] ?? "survey_title"}`
      );
}

const iconFor = (type) => QUESTION_TYPES[type].icon;

export default class SurveyBuilderEditor extends Component {
  @service composer;
  @service dialog;

  @tracked compact = false;
  @tracked previewing = false;

  #formApi;
  #verified;

  get answeredSurvey() {
    const model = this.composer.model;
    const survey = model?.editingPost && model.post?.surveys?.[0];
    return survey?.has_responses ? survey : null;
  }

  get hasQuestions() {
    return (this.#formApi?.get("questions") ?? []).length > 0;
  }

  get previewPost() {
    const title = this.#formApi?.get("title") ?? "";
    const questions = this.#formApi?.get("questions") ?? [];
    return {
      id: "survey-builder",
      surveys: [toPreviewSurvey({ title, questions })],
    };
  }

  @action
  resize([entry]) {
    this.compact =
      getComputedStyle(entry.target)
        .getPropertyValue("--survey-layout")
        .trim() === "compact";
    if (!this.compact) {
      this.previewing = false;
    }
  }

  @action
  togglePreview() {
    this.previewing = !this.previewing;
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

    const { markup, rejected = [] } = await writeSurvey(draft);
    this.#verified = markup ? { draft, markup } : null;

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
  deleteSurvey() {
    this.dialog.deleteConfirm({
      message: i18n(
        this.answeredSurvey
          ? "discourse_surveys.builder.confirm_delete_answered"
          : "discourse_surveys.builder.confirm_delete"
      ),
      didConfirm: () => {
        this.args.model.onSave("");
        this.args.onSaved?.();
      },
    });
  }

  @action
  async save(draft) {
    const markup =
      this.#verified?.draft === draft
        ? this.#verified.markup
        : (await writeSurvey(draft)).markup;
    this.#verified = null;
    if (!markup) {
      return;
    }

    this.args.model.onSave(markup);
    this.args.onSaved?.();
  }

  <template>
    {{#let (uniqueId) as |formId|}}
      {{yield
        (component Body editor=this formId=formId model=@model)
        (component Actions editor=this formId=formId model=@model)
      }}
    {{/let}}
  </template>
}

const Body = <template>
  <div class="survey-builder__form" {{dOnResize @editor.resize}}>
    <Form
      hidden={{@editor.previewing}}
      id={{@formId}}
      @data={{@model.draft}}
      @onRegisterApi={{@editor.registerApi}}
      @onSubmit={{@editor.save}}
      @validate={{@editor.validate}}
      as |form draft|
    >
      <div class="survey-builder__editor">
        {{#if @editor.answeredSurvey}}
          <p class="survey-builder__answered-notice">
            {{i18n "discourse_surveys.builder.answered_notice"}}
          </p>
        {{/if}}
        <form.Field
          @format="full"
          @name="title"
          @title={{i18n "discourse_surveys.builder.survey_title"}}
          @type="input"
          as |field|
        >
          <field.Control />
        </form.Field>

        <form.Collection
          class="survey-builder__questions"
          @name="questions"
          as |fields index question|
        >
          <SurveyBuilderQuestion
            @answeredSurvey={{@editor.answeredSurvey}}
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
              @action={{fn @editor.addQuestion type}}
              @icon={{iconFor type}}
              @label={{concat "discourse_surveys.builder.types." type}}
            />
          {{/each}}
        </div>
      </div>

    </Form>
    {{#if (or (not @editor.compact) @editor.previewing)}}
      <div class="survey-builder__preview">
        <div class="survey-builder__preview-header">
          {{dIcon "far-eye"}}
          <span class="survey-builder__preview-title">
            {{i18n "discourse_surveys.builder.preview.title"}}
          </span>
          <span class="survey-builder__preview-hint">
            {{i18n "discourse_surveys.builder.preview.hint"}}
          </span>
        </div>

        {{#if @editor.hasQuestions}}
          <div class="cooked">
            <div class="survey">
              <Survey
                @post={{@editor.previewPost}}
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
    {{/if}}
  </div>
</template>;

const Actions = <template>
  <DButton
    class="btn-primary survey-builder__save"
    form={{@formId}}
    @label={{if
      @model.isNew
      "discourse_surveys.builder.insert"
      "discourse_surveys.builder.update"
    }}
    @type="submit"
  />
  {{#if @editor.compact}}
    <DButton
      class="btn-default survey-builder__toggle-preview"
      @action={{@editor.togglePreview}}
      @disabled={{not @editor.hasQuestions}}
      @icon={{if @editor.previewing "pencil" "far-eye"}}
      @label={{if
        @editor.previewing
        "edit"
        "discourse_surveys.builder.preview.title"
      }}
    />
  {{/if}}
  {{yield}}
  {{#unless @model.isNew}}
    <DButton
      class="btn-transparent --danger survey-builder__delete"
      @action={{@editor.deleteSurvey}}
      @icon="trash-can"
      @title="discourse_surveys.builder.delete_survey"
    />
  {{/unless}}
</template>;
