import DAsyncContent from "discourse/ui-kit/d-async-content";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";
import { QUESTION_TYPES } from "../../lib/discourse-markdown/survey";
import { flatten } from "../../lib/survey-draft";
import { readSurvey } from "../../lib/survey-markup";

async function summarize(source) {
  const read = await readSurvey(source);
  const questions = read ? flatten(read.draft) : [];

  return {
    title: read?.draft.title,
    count: questions.length,
    unsupported: !read || read.unsupported,
    questions: questions.map(({ question, parent, when }) => ({
      icon: QUESTION_TYPES[question.type].icon,
      text: question.text,
      askedWhen:
        when &&
        i18n(`discourse_surveys.builder.summary.asked_when.${when.op}`, {
          question: parent.text,
          value: when.value,
        }),
    })),
  };
}

/**
 * How a survey looks in the rich editor: what it asks, not a survey to answer.
 */
const SurveyComposerPreview = <template>
  <div class="survey-composer-preview">
    <DAsyncContent @asyncData={{summarize}} @context={{@source}}>
      <:content as |survey|>
        <div class="survey-composer-preview__header">
          {{dIcon "list-check"}}
          <span class="survey-composer-preview__title">
            {{#if survey.title}}
              {{survey.title}}
            {{else}}
              {{i18n "discourse_surveys.builder.summary.untitled"}}
            {{/if}}
          </span>
          <span class="survey-composer-preview__count">
            {{i18n
              "discourse_surveys.builder.summary.questions"
              count=survey.count
            }}
          </span>
        </div>

        {{#if survey.questions.length}}
          <ul class="survey-composer-preview__questions">
            {{#each survey.questions as |question|}}
              <li
                class={{dConcatClass
                  "survey-composer-preview__question"
                  (if question.askedWhen "--follow-up")
                }}
              >
                {{dIcon question.icon}}
                <span class="survey-composer-preview__text">
                  {{question.text}}
                </span>
                {{#if question.askedWhen}}
                  <span class="survey-composer-preview__rule">
                    {{question.askedWhen}}
                  </span>
                {{/if}}
              </li>
            {{/each}}
          </ul>
        {{/if}}

        {{#if survey.unsupported}}
          <p class="survey-composer-preview__notice">
            {{i18n "discourse_surveys.builder.summary.unsupported"}}
          </p>
        {{/if}}
      </:content>
    </DAsyncContent>
  </div>
</template>;

export default SurveyComposerPreview;
