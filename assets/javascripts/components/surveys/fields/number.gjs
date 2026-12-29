import Component from "@glimmer/component";
import { concat, fn, hash } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import icon from "discourse/helpers/d-icon";
import { bind } from "discourse/lib/decorators";
import { or } from "discourse/truth-helpers";
import DInputTip from "discourse/ui-kit/d-input-tip";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import { i18n } from "discourse-i18n";
import { QUESTION_TYPES } from "../../../lib/discourse-markdown/survey";

const {
  min: DEFAULT_MIN,
  max: DEFAULT_MAX,
  maxChoices: MAX_INLINE_CHOICES,
} = QUESTION_TYPES.number.scale;

export default class SurveyNumber extends Component {
  get min() {
    return this.args.field.min ?? DEFAULT_MIN;
  }

  get max() {
    return this.args.field.max ?? DEFAULT_MAX;
  }

  get useInput() {
    return this.max - this.min + 1 > MAX_INLINE_CHOICES;
  }

  get numbers() {
    const numbers = [];
    for (let value = this.min; value <= this.max; value++) {
      numbers.push(value);
    }
    return numbers;
  }

  get invalid() {
    return this.args.response[this.args.field.digest] === null;
  }

  @action
  changed({ target }) {
    if (target.value === "" && !target.validity.badInput) {
      this.toggle("");
      return;
    }
    this.toggle(target.validity.valid ? target.valueAsNumber : null);
  }

  @action
  blurOnWheel(event) {
    if (document.activeElement === event.currentTarget) {
      event.currentTarget.blur();
    }
  }

  @action
  toggle(value) {
    this.args.toggleValue({
      fieldId: this.args.field.digest,
      value,
    });
  }

  @bind
  iconFor(value) {
    const isChosen = this.args.response[this.args.field.digest] === value;

    return isChosen ? "far-circle-check" : "far-circle";
  }

  <template>
    {{#if this.useInput}}
      <input
        aria-describedby={{dConcatClass
          (concat "survey-range-" @postId "-" @field.digest)
          @errorId
        }}
        aria-invalid={{if (or this.invalid @invalid) "true"}}
        aria-labelledby="survey-question-{{@postId}}-{{@field.digest}}"
        max={{this.max}}
        min={{this.min}}
        required={{@field.response_required}}
        step="1"
        type="number"
        {{on "input" this.changed}}
        {{on "wheel" this.blurOnWheel}}
      />
      <div id="survey-range-{{@postId}}-{{@field.digest}}">
        {{#let
          (i18n "discourse_surveys.number_range" max=this.max min=this.min)
          as |hint|
        }}
          {{#if this.invalid}}
            <DInputTip @validation={{hash failed=true reason=hint}} />
          {{else}}
            {{hint}}
          {{/if}}
        {{/let}}
      </div>
    {{else}}
      {{! template-lint-disable no-invalid-interactive }}
      {{#each this.numbers as |value|}}
        <li class="survey-field-number" {{on "click" (fn this.toggle value)}}>
          {{icon (this.iconFor value)}}
          <span>{{value}}</span>
        </li>
      {{/each}}
    {{/if}}
  </template>
}
