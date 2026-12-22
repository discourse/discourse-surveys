import { concat, fn, get } from "@ember/helper";
import { trustHTML } from "@ember/template";
import DButton from "discourse/ui-kit/d-button";
import DLoadMore from "discourse/ui-kit/d-load-more";
import DRelativeDate from "discourse/ui-kit/d-relative-date";
import dAvatar from "discourse/ui-kit/helpers/d-avatar";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import { i18n } from "discourse-i18n";
import AdminSurveyAnswer from "discourse/plugins/discourse-surveys/admin/components/admin-survey-answer";

const AdminSurveyResponsesTable = <template>
  <div class="survey-responses-scroll">
    <DLoadMore
      class="survey-responses-scroll__content"
      @action={{@loadMore}}
      @enabled={{@canLoadMore}}
      @isLoading={{@loading}}
      @rootMargin="0px 0px 100% 0px"
    >
      <table class="d-table survey-responses-table">
        <thead class="d-table__header">
          <tr>
            <th class="d-table__header-cell --respondent" scope="col">{{i18n
                "discourse_surveys.admin.respondent"
              }}</th>
            {{#each @fields as |field|}}
              <th
                class={{dConcatClass
                  "d-table__header-cell"
                  (concat "--" field.type)
                }}
                scope="col"
                title={{field.question_text}}
              >
                <div class="survey-responses-table__question">{{trustHTML
                    field.question
                  }}</div>
              </th>
            {{/each}}
          </tr>
        </thead>
        <tbody>
          {{#each @responses as |response|}}
            <tr class="d-table__row">
              <th class="d-table__cell --respondent" scope="row">
                <div class="survey-responses-table__respondent">
                  {{dAvatar response.user imageSize="small"}}
                  <div>
                    <DButton
                      class="btn-link survey-responses-table__open"
                      @action={{fn @openResponse response}}
                      @title="discourse_surveys.admin.view_response"
                      @translatedLabel={{response.user.username}}
                    />
                    <div class="survey-responses-table__date">
                      <DRelativeDate @date={{response.submitted_at}} />
                    </div>
                  </div>
                </div>
              </th>
              {{#each @fields as |field|}}
                <td class="d-table__cell --detail">
                  <div class="d-table__mobile-label">
                    <span>{{trustHTML field.question}}</span>
                  </div>
                  <div class="survey-responses-table__answer">
                    <AdminSurveyAnswer
                      @answer={{get response.answers field.id}}
                      @compact={{true}}
                      @field={{field}}
                    />
                  </div>
                </td>
              {{/each}}
            </tr>
          {{/each}}
        </tbody>
      </table>
    </DLoadMore>
  </div>
</template>;

export default AdminSurveyResponsesTable;
