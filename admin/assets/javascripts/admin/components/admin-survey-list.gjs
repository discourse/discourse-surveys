import { concat, fn } from "@ember/helper";
import { trustHTML } from "@ember/template";
import DButton from "discourse/components/d-button";
import getURL from "discourse/lib/get-url";
import { i18n } from "discourse-i18n";
import exportSurveyCsv from "discourse/plugins/discourse-surveys/admin/lib/export-survey-csv";

const AdminSurveyList = <template>
  {{#if @surveys.length}}
    <table class="d-table surveys-admin-table">
      <thead class="d-table__header">
        <tr>
          <th class="d-table__header-cell --overview">{{i18n
              "discourse_surveys.admin.survey_name"
            }}</th>
          <th class="d-table__header-cell --detail --topic">{{i18n
              "discourse_surveys.admin.topic"
            }}</th>
          <th class="d-table__header-cell --detail">{{i18n
              "discourse_surveys.admin.fields"
            }}</th>
          <th class="d-table__header-cell --detail">{{i18n
              "discourse_surveys.admin.responses"
            }}</th>
          <th class="d-table__header-cell --controls"></th>
        </tr>
      </thead>
      <tbody>
        {{#each @surveys as |survey|}}
          <tr class="d-table__row">
            <td class="d-table__cell --overview">{{trustHTML
                (if survey.title survey.title survey.name)
              }}</td>
            <td class="d-table__cell --detail --topic">
              <div class="d-table__mobile-label">{{i18n
                  "discourse_surveys.admin.topic"
                }}</div>
              <a href={{getURL (concat "/t/" survey.topic_id)}}>
                {{survey.topic_title}}
              </a>
            </td>
            <td class="d-table__cell --detail">
              <div class="d-table__mobile-label">{{i18n
                  "discourse_surveys.admin.fields"
                }}</div>
              {{survey.field_count}}
            </td>
            <td class="d-table__cell --detail">
              <div class="d-table__mobile-label">{{i18n
                  "discourse_surveys.admin.responses"
                }}</div>
              {{survey.response_count}}
            </td>
            <td class="d-table__cell --controls">
              {{#if survey.response_count}}
                <div class="d-table__cell-actions">
                  <DButton
                    @icon="eye"
                    @label="discourse_surveys.admin.view_responses"
                    @route="adminPlugins.show.discourse-surveys-export.show"
                    @routeModels={{survey.id}}
                    class="btn-default btn-small surveys-admin-view-responses"
                  />
                  <DButton
                    @action={{fn exportSurveyCsv survey.id}}
                    @icon="download"
                    @label="discourse_surveys.admin.export_csv"
                    class="btn-default btn-small"
                  />
                </div>
              {{/if}}
            </td>
          </tr>
        {{/each}}
      </tbody>
    </table>
  {{else}}
    <div class="admin-plugin-config-area__empty-list">
      {{i18n "discourse_surveys.admin.no_surveys"}}
    </div>
  {{/if}}
</template>;

export default AdminSurveyList;
