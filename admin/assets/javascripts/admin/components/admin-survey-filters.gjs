import Component from "@glimmer/component";
import { concat, fn } from "@ember/helper";
import { action } from "@ember/object";
import { trustHTML } from "@ember/template";
import Form from "discourse/components/form";
import DMenu from "discourse/float-kit/components/d-menu";
import { eq, or } from "discourse/truth-helpers";
import DButton from "discourse/ui-kit/d-button";
import { i18n } from "discourse-i18n";

const NO_ANSWER = "none";

function choicesFor(field) {
  let choices;

  if (field.type === "star") {
    choices = ["1", "2", "3", "4", "5"].map((rating) => ({
      value: rating,
      label: i18n("discourse_surveys.admin.star_rating", { rating }),
    }));
  } else if (field.type === "thumbs") {
    choices = [
      { value: "+1", label: i18n("discourse_surveys.admin.thumbs_up") },
      { value: "-1", label: i18n("discourse_surveys.admin.thumbs_down") },
    ];
  } else {
    choices = field.options.map(({ id, html }) => ({
      value: id.toString(),
      label: trustHTML(html),
    }));
  }

  return [
    ...choices,
    { value: NO_ANSWER, label: i18n("discourse_surveys.admin.no_answer") },
  ];
}

export default class AdminSurveyFilters extends Component {
  get questions() {
    return this.args.fields.map((field, index) => ({
      id: field.id,
      label: `${index + 1}. ${field.question_text}`,
    }));
  }

  get activeFilters() {
    return this.args.fields
      .filter((field) => this.args.filters[field.id])
      .map((field) => ({
        field,
        conditions: this.#describe(field, this.args.filters[field.id]),
      }));
  }

  @action
  fieldFor(id) {
    return this.args.fields.find((field) => field.id.toString() === `${id}`);
  }

  @action
  validate(data, { addError }) {
    const field = this.fieldFor(data.field);

    if (field && !this.#conditionFrom(field, data)) {
      addError("field", {
        title: i18n("discourse_surveys.admin.filters.question"),
        message: i18n("discourse_surveys.admin.filters.condition_required"),
      });
    }
  }

  @action
  async apply(closeMenu, data) {
    const field = this.fieldFor(data.field);
    await closeMenu();
    this.args.onChange({
      ...this.args.filters,
      [field.id]: this.#conditionFrom(field, data),
    });
  }

  @action
  remove(field) {
    const filters = { ...this.args.filters };
    delete filters[field.id];
    this.args.onChange(filters);
  }

  #conditionFrom(field, data) {
    if (field.type === "textarea" || field.type === "number") {
      if (data.match === "answered" || data.match === "unanswered") {
        return { answered: data.match === "answered" };
      }

      if (field.type === "textarea") {
        const text = data.text?.trim();
        return text ? { contains: text } : null;
      }

      const min = this.#toInteger(data.min);
      const max = this.#toInteger(data.max);
      return min === null && max === null ? null : { min, max };
    }

    const values = choicesFor(field)
      .filter((_, index) => data[`choice_${field.id}_${index}`])
      .map((choice) => choice.value);
    return values.length ? { values } : null;
  }

  #toInteger(value) {
    const number = parseInt(value, 10);
    return Number.isNaN(number) ? null : number;
  }

  #describe(field, condition) {
    if (condition.values) {
      return choicesFor(field)
        .filter((choice) => condition.values.includes(choice.value))
        .map((choice) => choice.label);
    }

    if ("answered" in condition) {
      return [
        i18n(
          `discourse_surveys.admin.${condition.answered ? "filters.answered" : "no_answer"}`
        ),
      ];
    }

    if (condition.contains) {
      return [
        i18n("discourse_surveys.admin.filters.contains_text", {
          text: condition.contains,
        }),
      ];
    }

    const { min, max } = condition;
    if (min === null) {
      return [i18n("discourse_surveys.admin.filters.at_most", { max })];
    }
    if (max === null) {
      return [i18n("discourse_surveys.admin.filters.at_least", { min })];
    }
    return [i18n("discourse_surveys.admin.filters.range", { min, max })];
  }

  <template>
    <DMenu
      @icon="filter"
      @identifier="survey-filter-menu"
      @label={{i18n "discourse_surveys.admin.filters.add"}}
      @modalForMobile={{true}}
      @placement="bottom-start"
      @triggerClass="btn-default"
    >
      <:content as |menu|>
        <Form
          class="survey-filter-form"
          @onSubmit={{fn this.apply menu.close}}
          @validate={{this.validate}}
          as |form data|
        >
          <form.Field
            @format="full"
            @name="field"
            @title={{i18n "discourse_surveys.admin.filters.question"}}
            @type="select"
            @validation="required"
            as |control|
          >
            <control.Control as |select|>
              {{#each this.questions as |question|}}
                <select.Option @value={{question.id}}>
                  {{question.label}}
                </select.Option>
              {{/each}}
            </control.Control>
          </form.Field>

          {{#let (this.fieldFor data.field) as |field|}}
            {{#if field}}
              {{#if (or (eq field.type "textarea") (eq field.type "number"))}}
                <form.Field
                  @format="full"
                  @name="match"
                  @title={{i18n "discourse_surveys.admin.filters.condition"}}
                  @type="select"
                  as |control|
                >
                  <control.Control
                    @includeNone={{true}}
                    @nonePlaceholder={{if
                      (eq field.type "number")
                      (i18n "discourse_surveys.admin.filters.between")
                      (i18n "discourse_surveys.admin.filters.contains")
                    }}
                    as |select|
                  >
                    <select.Option @value="answered">
                      {{i18n "discourse_surveys.admin.filters.answered"}}
                    </select.Option>
                    <select.Option @value="unanswered">
                      {{i18n "discourse_surveys.admin.no_answer"}}
                    </select.Option>
                  </control.Control>
                </form.Field>

                {{#unless data.match}}
                  {{#if (eq field.type "number")}}
                    <form.InputGroup as |group|>
                      <group.Field
                        @name="min"
                        @title={{i18n "discourse_surveys.admin.filters.min"}}
                        @type="input-number"
                        as |control|
                      >
                        <control.Control />
                      </group.Field>
                      <group.Field
                        @name="max"
                        @title={{i18n "discourse_surveys.admin.filters.max"}}
                        @type="input-number"
                        as |control|
                      >
                        <control.Control />
                      </group.Field>
                    </form.InputGroup>
                  {{else}}
                    <form.Field
                      @format="full"
                      @name="text"
                      @title={{i18n "discourse_surveys.admin.filters.text"}}
                      @type="input"
                      as |control|
                    >
                      <control.Control />
                    </form.Field>
                  {{/if}}
                {{/unless}}
              {{else}}
                <form.CheckboxGroup
                  @title={{i18n "discourse_surveys.admin.filters.any_of"}}
                  as |group|
                >
                  {{#each (choicesFor field) key="value" as |choice index|}}
                    <group.Field
                      @name={{concat "choice_" field.id "_" index}}
                      @title={{choice.label}}
                      @type="checkbox"
                      as |control|
                    >
                      <control.Control />
                    </group.Field>
                  {{/each}}
                </form.CheckboxGroup>
              {{/if}}
            {{/if}}
          {{/let}}

          <form.Submit @label="discourse_surveys.admin.filters.apply" />
        </Form>
      </:content>
    </DMenu>

    {{#if this.activeFilters.length}}
      <ul class="survey-active-filters">
        {{#each this.activeFilters as |filter|}}
          <li class="survey-active-filters__item">
            <span class="survey-active-filters__question">
              {{filter.field.question_text}}
            </span>
            {{#each filter.conditions as |condition index|}}
              {{#if index}}<span>{{i18n
                    "discourse_surveys.admin.filters.or"
                  }}</span>{{/if}}
              <strong>{{condition}}</strong>
            {{/each}}
            <DButton
              class="btn-transparent btn-small survey-active-filters__remove"
              @action={{fn this.remove filter.field}}
              @icon="xmark"
              @title="discourse_surveys.admin.filters.remove"
            />
          </li>
        {{/each}}
        <li>
          <DButton
            class="btn-link survey-active-filters__clear"
            @action={{@onClear}}
            @label="discourse_surveys.admin.filters.clear"
          />
        </li>
      </ul>
    {{/if}}
  </template>
}
