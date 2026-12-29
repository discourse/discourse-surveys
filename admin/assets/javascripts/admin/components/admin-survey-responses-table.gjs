import { concat, get } from "@ember/helper";
import { trustHTML } from "@ember/template";
import getURL from "discourse/lib/get-url";
import DLoadMore from "discourse/ui-kit/d-load-more";
import DRelativeDate from "discourse/ui-kit/d-relative-date";
import dAvatar from "discourse/ui-kit/helpers/d-avatar";
import { i18n } from "discourse-i18n";
import AdminSurveyAnswer from "discourse/plugins/discourse-surveys/admin/components/admin-survey-answer";

const AdminSurveyResponsesTable = <template>
  <div class="survey-responses-table__scroll">
    <DLoadMore
      @action={{@loadMore}}
      @enabled={{@canLoadMore}}
      @isLoading={{@loading}}
    >
      <table class="survey-responses-table">
        <thead>
          <tr>
            <th class="survey-responses-table__th --respondent" scope="col">
              {{i18n "discourse_surveys.admin.respondent"}}
            </th>
            {{#each @fields as |field|}}
              <th class="survey-responses-table__th" scope="col">
                {{trustHTML field.question}}
              </th>
            {{/each}}
            <th class="survey-responses-table__th --submitted" scope="col">
              {{i18n "discourse_surveys.admin.submitted"}}
            </th>
          </tr>
        </thead>
        <tbody>
          {{#each @responses key="id" as |response|}}
            <tr>
              <td class="survey-responses-table__cell --respondent">
                <a
                  class="survey-responses-table__respondent"
                  href={{getURL (concat "/u/" response.username)}}
                >
                  {{dAvatar response imageSize="small"}}
                  <span>{{response.username}}</span>
                </a>
              </td>
              {{#each @fields as |field|}}
                <td class="survey-responses-table__cell">
                  <AdminSurveyAnswer
                    @answer={{get response.answers field.id}}
                    @field={{field}}
                  />
                </td>
              {{/each}}
              <td class="survey-responses-table__cell --submitted">
                <DRelativeDate @date={{response.submitted_at}} />
              </td>
            </tr>
          {{/each}}
        </tbody>
      </table>
    </DLoadMore>
  </div>
</template>;

export default AdminSurveyResponsesTable;
