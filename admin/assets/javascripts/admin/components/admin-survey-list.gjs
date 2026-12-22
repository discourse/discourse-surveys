import { concat, fn } from "@ember/helper";
import { LinkTo } from "@ember/routing";
import { trustHTML } from "@ember/template";
import DMenu from "discourse/float-kit/components/d-menu";
import getURL from "discourse/lib/get-url";
import DButton from "discourse/ui-kit/d-button";
import DDropdownMenu from "discourse/ui-kit/d-dropdown-menu";
import { i18n } from "discourse-i18n";
import exportSurveyCsv from "discourse/plugins/discourse-surveys/admin/lib/export-survey-csv";

function exportAndClose(surveyId, closeMenu) {
  exportSurveyCsv(surveyId);
  closeMenu();
}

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
            <td class="d-table__cell --overview">
              {{#let
                (trustHTML (if survey.title survey.title survey.name))
                as |title|
              }}
                {{#if survey.response_count}}
                  <LinkTo
                    @model={{survey.id}}
                    @route="adminPlugins.show.discourse-surveys-export.show"
                  >{{title}}</LinkTo>
                {{else}}
                  {{title}}
                {{/if}}
              {{/let}}
            </td>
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
                  <DMenu
                    @icon="ellipsis-vertical"
                    @identifier="survey-menu"
                    @placement="bottom-end"
                    @title={{i18n "more_options"}}
                    @triggerClass="btn-default btn-small"
                  >
                    <:content as |menu|>
                      <DDropdownMenu as |dropdown|>
                        <dropdown.item>
                          <DButton
                            class="btn-transparent surveys-admin-view-responses"
                            @icon="eye"
                            @label="discourse_surveys.admin.view_responses"
                            @route="adminPlugins.show.discourse-surveys-export.show"
                            @routeModels={{survey.id}}
                          />
                        </dropdown.item>
                        <dropdown.item>
                          <DButton
                            class="btn-transparent"
                            @action={{fn exportAndClose survey.id menu.close}}
                            @icon="download"
                            @label="discourse_surveys.admin.export_csv"
                          />
                        </dropdown.item>
                      </DDropdownMenu>
                    </:content>
                  </DMenu>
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
