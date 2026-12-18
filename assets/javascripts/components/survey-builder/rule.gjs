import Component from "@glimmer/component";
import { concat } from "@ember/helper";
import { action } from "@ember/object";
import { i18n } from "discourse-i18n";
import { SHOW_IF } from "../../lib/discourse-markdown/survey";
import { ruleValues, withOperator } from "../../lib/survey-draft";

const OPERATORS = Object.keys(SHOW_IF);

/**
 * The rule that shows a follow-up question. Both controls are lists built from
 * the source question, so a rule the server would refuse cannot be picked.
 */
export default class SurveyBuilderRule extends Component {
  // A value the source no longer allows stays listed, so the control shows
  // what the rule holds until the author picks another.
  get values() {
    const { rule, source } = this.args;
    const values = ruleValues(source, rule.op);

    return values.includes(rule.value) ? values : [rule.value, ...values];
  }

  @action
  setOperator(op, { set, parentName }) {
    set(parentName, withOperator(this.args.rule, op, this.args.source));
  }

  @action
  setValue(value, { set, name }) {
    set(name, Number(value));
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
    </div>
  </template>
}
