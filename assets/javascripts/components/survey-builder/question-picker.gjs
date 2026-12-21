import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn, hash } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import DButton from "discourse/ui-kit/d-button";
import DFilterInput from "discourse/ui-kit/d-filter-input";
import { i18n } from "discourse-i18n";
import { QUESTION_TYPES } from "../../lib/discourse-markdown/survey";

export default class QuestionPicker extends Component {
  @tracked query = "";

  get matches() {
    const term = this.query.trim().replace(/^\//, "").toLocaleLowerCase();
    return Object.entries(QUESTION_TYPES)
      .map(([type, { icon }]) => ({
        type,
        icon,
        label: i18n(`discourse_surveys.builder.types.${type}`),
      }))
      .filter(
        ({ type, label }) =>
          type.startsWith(term) || label.toLocaleLowerCase().includes(term)
      );
  }

  @action
  filter(event) {
    this.query = event.target.value;
  }

  @action
  add(type) {
    this.query = "";
    this.args.onAdd(type);
  }

  @action
  keyDown(event) {
    if (event.isComposing) {
      return;
    }
    if (event.key === "Escape") {
      this.query = "";
      event.target.blur();
    } else if (event.key === "Enter") {
      event.preventDefault();
      if (this.matches.length) {
        this.add(this.matches[0].type);
      }
    }
  }

  <template>
    <div class="survey-builder__picker">
      <DFilterInput
        class="survey-builder__picker-input"
        aria-label={{i18n "discourse_surveys.builder.add_question"}}
        placeholder={{i18n "discourse_surveys.builder.find_question"}}
        @filterAction={{this.filter}}
        @icons={{hash left="plus"}}
        @value={{this.query}}
        {{on "keydown" this.keyDown}}
      />
      <div class="survey-builder__types">
        {{#each this.matches as |option|}}
          <DButton
            class="btn-flat survey-builder__add-type"
            data-question-type={{option.type}}
            @action={{fn this.add option.type}}
            @icon={{option.icon}}
            @translatedLabel={{option.label}}
          />
        {{else}}
          <span role="status">{{i18n
              "discourse_surveys.builder.no_matches"
            }}</span>
        {{/each}}
      </div>
    </div>
  </template>
}
