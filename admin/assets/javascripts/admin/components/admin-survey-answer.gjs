import Component from "@glimmer/component";
import { trustHTML } from "@ember/template";
import { eq } from "discourse/truth-helpers";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

export default class AdminSurveyAnswer extends Component {
  get options() {
    const { answer, field } = this.args;
    return Array.isArray(answer)
      ? field.options.filter((option) => answer.includes(option.id))
      : [];
  }

  <template>
    {{#if this.options.length}}
      <ul class="survey-answer__options">
        {{#each this.options as |option|}}
          <li>{{trustHTML option.html}}</li>
        {{/each}}
      </ul>
    {{else if @answer}}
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
