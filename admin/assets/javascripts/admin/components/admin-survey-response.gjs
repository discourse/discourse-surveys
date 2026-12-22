import { trustHTML } from "@ember/template";
import { eq } from "discourse/truth-helpers";
import DRelativeDate from "discourse/ui-kit/d-relative-date";
import DUserInfo from "discourse/ui-kit/d-user-info";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

const AdminSurveyResponse = <template>
  <article class="survey-response">
    <header class="survey-response__header">
      <DUserInfo @user={{@response.user}} />
      <span class="survey-response__date">
        <DRelativeDate @date={{@response.submitted_at}} />
      </span>
    </header>

    <dl class="survey-response__answers">
      {{#each @response.answers as |answer|}}
        <dt class="survey-response__question">{{trustHTML answer.question}}</dt>
        <dd class="survey-response__answer">
          {{#if answer.options.length}}
            <ul class="survey-response__options">
              {{#each answer.options as |option|}}
                <li>{{trustHTML option}}</li>
              {{/each}}
            </ul>
          {{else if answer.value}}
            {{#if (eq answer.type "thumbs")}}
              {{#if (eq answer.value "+1")}}
                {{dIcon "thumbs-up"}}
                {{i18n "discourse_surveys.admin.thumbs_up"}}
              {{else}}
                {{dIcon "thumbs-down"}}
                {{i18n "discourse_surveys.admin.thumbs_down"}}
              {{/if}}
            {{else if (eq answer.type "star")}}
              {{dIcon "star"}}
              {{i18n "discourse_surveys.admin.star_rating" rating=answer.value}}
            {{else}}
              <span class="survey-response__text">{{answer.value}}</span>
            {{/if}}
          {{else}}
            <span class="survey-response__no-answer">{{i18n
                "discourse_surveys.admin.no_answer"
              }}</span>
          {{/if}}
        </dd>
      {{/each}}
    </dl>
  </article>
</template>;

export default AdminSurveyResponse;
