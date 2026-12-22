import Component from "@glimmer/component";
import { concat } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { i18n } from "discourse-i18n";
import { QUESTION_TYPES, SHOW_IF } from "../../lib/discourse-markdown/survey";
import { ruleBounds, withOperator } from "../../lib/survey-draft";
import { blurOnWheel } from "./question";

const OPERATORS = Object.keys(SHOW_IF);

export default class SurveyBuilderRule extends Component {
  get bounds() {
    return ruleBounds(this.args.source, this.args.rule.op);
  }

  get useInput() {
    const bounds = this.bounds;
    return (
      bounds &&
      bounds.max - bounds.min >= QUESTION_TYPES.number.scale.maxChoices
    );
  }

  // A value the source no longer allows stays listed, so the control shows
  // what the rule holds until the author picks another.
  get values() {
    const { rule } = this.args;
    const bounds = this.bounds;
    const values =
      bounds && !this.useInput
        ? Array.from(
            { length: bounds.max - bounds.min + 1 },
            (_, i) => bounds.min + i
          )
        : [];

    return rule.value == null || values.includes(rule.value)
      ? values
      : [rule.value, ...values];
  }

  @action
  setOperator(op, { set, parentName }) {
    set(parentName, withOperator(this.args.rule, op, this.args.source));
  }

  @action
  setValue(value, { set, name }) {
    set(name, value === "" || value === null ? null : Number(value));
  }

  <template>
    <div class="survey-builder-rule">
      <span class="survey-builder-rule__label">
        {{i18n "discourse_surveys.builder.rule.label"}}
      </span>

      <@fields.Field
        class="survey-builder-rule__operator"
        @name="op"
        @onSet={{this.setOperator}}
        @showTitle={{false}}
        @title={{i18n "discourse_surveys.builder.rule.operator"}}
        @type="select"
        as |field|
      >
        <field.Control
          aria-label={{i18n "discourse_surveys.builder.rule.operator"}}
          @includeNone={{false}}
          as |select|
        >
          {{#each OPERATORS as |op|}}
            <select.Option @value={{op}}>
              {{i18n (concat "discourse_surveys.builder.rule.operators." op)}}
            </select.Option>
          {{/each}}
        </field.Control>
      </@fields.Field>

      {{#if this.useInput}}
        <@fields.Field
          class="survey-builder-rule__value"
          @name="value"
          @showTitle={{false}}
          @title={{i18n "discourse_surveys.builder.rule.value"}}
          @type="input-number"
          as |field|
        >
          <field.Control
            aria-label={{i18n "discourse_surveys.builder.rule.value"}}
            max={{this.bounds.max}}
            min={{this.bounds.min}}
            step="1"
            {{on "wheel" blurOnWheel}}
          />
        </@fields.Field>
      {{else}}
        <@fields.Field
          class="survey-builder-rule__value"
          @name="value"
          @onSet={{this.setValue}}
          @showTitle={{false}}
          @title={{i18n "discourse_surveys.builder.rule.value"}}
          @type="select"
          as |field|
        >
          <field.Control
            aria-label={{i18n "discourse_surveys.builder.rule.value"}}
            @includeNone={{false}}
            as |select|
          >
            {{#each this.values as |value|}}
              <select.Option @value={{value}}>{{value}}</select.Option>
            {{/each}}
          </field.Control>
        </@fields.Field>
      {{/if}}
    </div>
  </template>
}
