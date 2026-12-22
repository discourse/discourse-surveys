import Component from "@glimmer/component";
import { trustHTML } from "@ember/template";
import { eq } from "discourse/truth-helpers";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

const COMPACT_OPTIONS = 2;

export default class AdminSurveyAnswer extends Component {
  get options() {
    const { answer, field } = this.args;
    return Array.isArray(answer)
      ? field.options.filter((option) => answer.includes(option.id))
      : [];
  }

  get visibleOptions() {
    return this.args.compact
      ? this.options.slice(0, COMPACT_OPTIONS)
      : this.options;
  }

  get hiddenCount() {
    return this.options.length - this.visibleOptions.length;
  }

  get hasValue() {
    return !!this.args.answer?.toString().trim();
  }

  <template>
    {{#if this.options.length}}
      <ul class="survey-answer__options">
        {{#each this.visibleOptions as |option|}}
          <li class="survey-answer__option">{{trustHTML option.html}}</li>
        {{/each}}
        {{#if this.hiddenCount}}
          <li class="survey-answer__more">{{i18n
              "discourse_surveys.admin.more_options"
              count=this.hiddenCount
            }}</li>
        {{/if}}
      </ul>
    {{else if this.hasValue}}
      {{#if (eq @field.type "thumbs")}}
        {{#if (eq @answer "+1")}}
          {{dIcon "thumbs-up"}}
          {{i18n "discourse_surveys.admin.thumbs_up"}}
        {{else}}
          {{dIcon "thumbs-down"}}
          {{i18n "discourse_surveys.admin.thumbs_down"}}
        {{/if}}
      {{else if (eq @field.type "star")}}
        {{dIcon "star"}}
        {{i18n "discourse_surveys.admin.star_rating" rating=@answer}}
      {{else}}
        <div class="survey-answer__text">{{@answer}}</div>
      {{/if}}
    {{else}}
      <span class="survey-answer__none">{{i18n
          "discourse_surveys.admin.no_answer"
        }}</span>
    {{/if}}
  </template>
}
