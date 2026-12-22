import Component from "@glimmer/component";
import { concat, fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { schedule } from "@ember/runloop";
import { service } from "@ember/service";
import { gt, not, or } from "discourse/truth-helpers";
import DButton from "discourse/ui-kit/d-button";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";
import {
  fieldDigest,
  QUESTION_TYPES,
} from "../../lib/discourse-markdown/survey";
import { newFollowUp, newQuestion } from "../../lib/survey-draft";
import ChoiceList from "./choice-list";
import SurveyBuilderRule from "./rule";

const TYPES = Object.keys(QUESTION_TYPES);

const newChoice = () => "";
const choiceLabel = (choice) =>
  choice || i18n("discourse_surveys.builder.untitled_choice");

export function blurOnWheel(event) {
  if (document.activeElement === event.currentTarget) {
    event.currentTarget.blur();
  }
}

/**
 * Moves the focus to a field the form is about to render.
 *
 * @param {string} name the form path of the field
 */
export function focusField(name) {
  schedule("afterRender", () =>
    document
      .querySelector(`.survey-builder [data-name="${name}"] input`)
      ?.focus()
  );
}

/**
 * One question of the builder, with its follow-up questions nested inside it.
 *
 * `@fields` is what the form yields for the question: an item of the questions
 * collection, or the `question` object of a follow-up. `@siblings` is the list
 * the question is in and `@siblingsPath` its form path. A follow-up also gets
 * its `@rule`, the `@ruleFields` to edit it with, and its `@source` question.
 */
export default class SurveyBuilderQuestion extends Component {
  @service dialog;

  get type() {
    return QUESTION_TYPES[this.args.question.type];
  }

  get locked() {
    const {
      answeredSurvey,
      question: { origin },
    } = this.args;
    return Boolean(
      origin &&
      answeredSurvey?.fields.some(
        (field) =>
          field.digest === origin.digest ||
          (!field.question_key && field.digest === fieldDigest(origin.text))
      )
    );
  }

  get followUpsPath() {
    return `${this.args.path}.followUps`;
  }

  get heading() {
    return this.args.rule
      ? i18n("discourse_surveys.builder.follow_up")
      : i18n("discourse_surveys.builder.question_number", {
          number: this.args.index + 1,
        });
  }

  get choicesPath() {
    return `${this.args.path}.choices`;
  }

  get isFirst() {
    return this.args.index === 0;
  }

  get isLast() {
    return this.args.index === this.args.siblings.length - 1;
  }

  // Rules compare against a number, so a question keeps a scale while it has
  // follow-up questions.
  get availableTypes() {
    return this.args.question.followUps.length > 0
      ? TYPES.filter((type) => QUESTION_TYPES[type].scale)
      : TYPES;
  }

  @action
  setType(type, { set, name }) {
    set(name, type);

    const { choices } = this.args.question;
    if (QUESTION_TYPES[type].choices && choices.length === 0) {
      set(this.choicesPath, newQuestion(type).choices);
    }
  }

  @action
  async addFollowUp() {
    const index = this.args.question.followUps.length;

    await this.args.form.addItemToCollection(
      this.followUpsPath,
      newFollowUp(this.args.question)
    );
    focusField(`${this.followUpsPath}.${index}.question.text`);
  }

  @action
  async changeChoices(choices) {
    const index = this.args.question.choices.length;
    await this.args.form.set(this.choicesPath, choices);
    if (choices.length > index) {
      focusField(`${this.choicesPath}.${index}`);
    }
  }

  @action
  nextChoiceOnEnter(index, event) {
    if (event.key !== "Enter" || event.isComposing) {
      return;
    }

    event.preventDefault();
    const { choices } = this.args.question;
    if (index + 1 < choices.length) {
      focusField(`${this.choicesPath}.${index + 1}`);
    } else {
      this.changeChoices([...choices, newChoice()]);
    }
  }

  @action
  pasteChoices(index, event) {
    const lines = event.clipboardData
      .getData("text")
      .split("\n")
      .map((line) => line.trim())
      .filter(Boolean);

    // A single line, or text pasted into a choice that has some, is a plain paste.
    if (lines.length < 2 || event.target.value) {
      return;
    }

    event.preventDefault();

    const choices = [...this.args.question.choices];
    choices.splice(index, 1, ...lines);
    this.args.form.set(this.choicesPath, choices);
  }

  @action
  move(offset) {
    const { index, siblings } = this.args;
    const moved = [...siblings];
    moved.splice(index + offset, 0, ...moved.splice(index, 1));

    this.args.form.set(this.args.siblingsPath, moved);
  }

  @action
  remove() {
    const count = this.args.question.followUps.length;

    if (count === 0) {
      return this.args.onRemove();
    }

    this.dialog.deleteConfirm({
      message: i18n("discourse_surveys.builder.confirm_remove", { count }),
      didConfirm: this.args.onRemove,
    });
  }

  <template>
    <div
      class={{dConcatClass "survey-builder-question" (if @rule "--follow-up")}}
      data-question-path={{@path}}
    >
      <div class="survey-builder-question__header">
        <span class="survey-builder-question__name">
          {{dIcon this.type.icon}}
          {{this.heading}}
        </span>

        <DButton
          class="btn-default btn-small survey-builder-question__requirement"
          @action={{fn @form.set (concat @path ".required")}}
          @actionParam={{not @question.required}}
          @ariaPressed={{@question.required}}
          @label={{if
            @question.required
            "discourse_surveys.builder.required"
            "discourse_surveys.builder.optional"
          }}
          @title={{if
            @question.required
            "discourse_surveys.builder.make_optional"
            "discourse_surveys.builder.make_required"
          }}
          @translatedAriaLabel={{i18n
            "discourse_surveys.builder.required_response"
            label=(or @question.text this.heading)
          }}
        />
        <div
          aria-label={{i18n
            "discourse_surveys.builder.actions"
            label=(or @question.text this.heading)
          }}
          class="survey-builder-question__actions"
          role="group"
        >
          {{#if (gt @siblings.length 1)}}
            <DButton
              class="btn-default btn-small survey-builder-question__move-up"
              @action={{fn this.move -1}}
              @disabled={{this.isFirst}}
              @icon="arrow-up"
              @title="discourse_surveys.builder.move_up"
            />
            <DButton
              class="btn-default btn-small survey-builder-question__move-down"
              @action={{fn this.move 1}}
              @disabled={{this.isLast}}
              @icon="arrow-down"
              @title="discourse_surveys.builder.move_down"
            />
          {{/if}}
          <DButton
            class="btn-default btn-small --danger survey-builder-question__remove"
            @action={{this.remove}}
            @disabled={{this.locked}}
            @icon="trash-can"
            @title="discourse_surveys.builder.remove_question"
          />
        </div>
      </div>

      {{#if @rule}}
        <SurveyBuilderRule
          @fields={{@ruleFields}}
          @rule={{@rule}}
          @source={{@source}}
        />
      {{/if}}

      <@fields.Field
        class="survey-builder-question__type"
        @disabled={{this.locked}}
        @name="type"
        @onSet={{this.setType}}
        @showOptional={{false}}
        @title={{i18n "discourse_surveys.builder.answer_type"}}
        @type="select"
        as |field|
      >
        <field.Control @includeNone={{false}} as |select|>
          {{#each this.availableTypes as |type|}}
            <select.Option @value={{type}}>
              {{i18n (concat "discourse_surveys.builder.types." type)}}
            </select.Option>
          {{/each}}
        </field.Control>
      </@fields.Field>

      <@fields.Field
        class="survey-builder-question__text"
        @format="full"
        @name="text"
        @showOptional={{false}}
        @title={{i18n "discourse_surveys.builder.question"}}
        @type="input"
        as |field|
      >
        <field.Control />
      </@fields.Field>

      {{#if this.type.choices}}
        {{#if this.locked}}
          <@form.Fieldset @title={{i18n "discourse_surveys.builder.choices"}}>
            <ol>
              {{#each @question.choices as |choice|}}
                <li>{{choice}}</li>
              {{/each}}
            </ol>
          </@form.Fieldset>
        {{else}}
          <ChoiceList
            @choices={{@question.choices}}
            @form={{@form}}
            @labelFor={{choiceLabel}}
            @minimum={{1}}
            @newChoice={{newChoice}}
            @onChange={{this.changeChoices}}
            @title={{i18n "discourse_surveys.builder.choices"}}
            as |choice index label|
          >
            <@form.Object
              @name={{concat this.choicesPath "." index}}
              as |option|
            >
              <option.Field
                class="survey-builder-question__choice"
                @format="full"
                @showTitle={{false}}
                @title={{label}}
                @type="input"
                as |field|
              >
                <field.Control
                  aria-label={{label}}
                  placeholder={{label}}
                  {{on "keydown" (fn this.nextChoiceOnEnter index)}}
                  {{on "paste" (fn this.pasteChoices index)}}
                />
              </option.Field>
            </@form.Object>
          </ChoiceList>
        {{/if}}
      {{/if}}

      {{#if this.type.scale.editable}}
        <div class="survey-builder-question__range">
          <@fields.Field
            @name="min"
            @showOptional={{false}}
            @title={{i18n "discourse_surveys.builder.minimum"}}
            @type="input-number"
            as |field|
          >
            <field.Control
              placeholder={{this.type.scale.min}}
              {{on "wheel" blurOnWheel}}
            />
          </@fields.Field>

          <@fields.Field
            @name="max"
            @showOptional={{false}}
            @title={{i18n "discourse_surveys.builder.maximum"}}
            @type="input-number"
            as |field|
          >
            <field.Control
              placeholder={{this.type.scale.max}}
              {{on "wheel" blurOnWheel}}
            />
          </@fields.Field>
        </div>
      {{/if}}

      {{#if this.type.scale}}
        <@fields.Collection
          class="survey-builder-question__follow-ups"
          @name="followUps"
          as |followUp index|
        >
          <followUp.Object @name="when" as |ruleFields rule|>
            <followUp.Object @name="question" as |child childQuestion|>
              <SurveyBuilderQuestion
                @answeredSurvey={{@answeredSurvey}}
                @fields={{child}}
                @form={{@form}}
                @index={{index}}
                @onRemove={{fn followUp.remove index}}
                @path={{concat this.followUpsPath "." index ".question"}}
                @question={{childQuestion}}
                @rule={{rule}}
                @ruleFields={{ruleFields}}
                @siblings={{@question.followUps}}
                @siblingsPath={{this.followUpsPath}}
                @source={{@question}}
              />
            </followUp.Object>
          </followUp.Object>
        </@fields.Collection>

        <DButton
          class="btn-default btn-small survey-builder-question__add-follow-up"
          @action={{this.addFollowUp}}
          @icon="code-branch"
          @label="discourse_surveys.builder.add_follow_up"
        />
      {{/if}}
    </div>
  </template>
}
