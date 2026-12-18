import Component from "@glimmer/component";
import { concat, fn } from "@ember/helper";
import { action } from "@ember/object";
import { getOwner } from "@ember/owner";
import Form from "discourse/components/form";
import DButton from "discourse/ui-kit/d-button";
import DModal from "discourse/ui-kit/d-modal";
import DModalCancel from "discourse/ui-kit/d-modal-cancel";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";
import { QUESTION_TYPES } from "../../lib/discourse-markdown/survey";
import {
  emptyDraft,
  newQuestion,
  PREVIEW_NAME,
  toPreviewSurvey,
} from "../../lib/survey-draft";
import { readSurvey, writeSurvey } from "../../lib/survey-markup";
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

/**
 * Opens the builder on the survey in `text`, or on a new survey when it has
 * none, and calls `onSave` with markup that was read back and verified.
 * `previous` is the block that markup replaces, or null for a new survey.
 *
 * @param {import("discourse/services/modal").default} modal
 * @param {Object} options
 * @param {string} options.text Markdown that may hold a survey.
 * @param {(markup: string, previous: string|null) => void} options.onSave
 */
export async function openSurveyBuilder(modal, { text, onSave }) {
  const read = await readSurvey(text);

  // A survey inside a quote or a list is indented in the text, so the block
  // that was read cannot be found there to replace.
  if (read && (read.unsupported || !text.includes(read.source))) {
    getOwner(modal)
      .lookup("service:dialog")
      .alert(i18n("discourse_surveys.builder.unsupported"));
    return;
  }

  modal.show(SurveyBuilderModal, {
    model: {
      draft: read?.draft ?? emptyDraft(),
      isNew: !read,
      onSave: (markup) => onSave(markup, read?.source ?? null),
    },
  });
}

export default class SurveyBuilderModal extends Component {
  #formApi;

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
  submit() {
    this.#formApi.submit();
  }

  @action
  async validate(draft, { addError }) {
    // Some problems sit on a path without a field, which the form never clears.
    this.#formApi.removeErrors();

    const { rejected = [] } = await writeSurvey(draft);

    rejected.forEach(({ path, code }) =>
      addError(path, {
        title: problemTitle(path),
        message: i18n(`discourse_surveys.builder.problems.${code}`, {
          max: QUESTION_TYPES.number.scale.maxChoices,
        }),
      })
    );
  }

  @action
  async save(draft) {
    const { markup } = await writeSurvey(draft);

    this.args.model.onSave(markup);
    this.args.closeModal();
  }

  <template>
    <DModal
      class="survey-builder"
      @closeModal={{@closeModal}}
      @inline={{@inline}}
      @submitOnEnter={{false}}
      @title={{i18n
        (if
          @model.isNew
          "discourse_surveys.builder.title"
          "discourse_surveys.builder.edit"
        )
      }}
    >
      <:body>
        <Form
          class="survey-builder__form"
          @data={{@model.draft}}
          @onRegisterApi={{this.registerApi}}
          @onSubmit={{this.save}}
          @validate={{this.validate}}
          as |form draft|
        >
          <div class="survey-builder__editor">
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
          </div>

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
      </:body>

      <:footer>
        <DButton
          class="btn-primary survey-builder__save"
          @action={{this.submit}}
          @label={{if
            @model.isNew
            "discourse_surveys.builder.insert"
            "discourse_surveys.builder.update"
          }}
        />
        <DModalCancel @close={{@closeModal}} />
      </:footer>
    </DModal>
  </template>
}
