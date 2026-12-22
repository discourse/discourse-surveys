import { get } from "@ember/helper";
import { trustHTML } from "@ember/template";
import DModal from "discourse/ui-kit/d-modal";
import DRelativeDate from "discourse/ui-kit/d-relative-date";
import DUserInfo from "discourse/ui-kit/d-user-info";
import { i18n } from "discourse-i18n";
import AdminSurveyAnswer from "discourse/plugins/discourse-surveys/admin/components/admin-survey-answer";

const AdminSurveyResponse = <template>
  <DModal
    class="survey-response-modal"
    @closeModal={{@closeModal}}
    @title={{i18n "discourse_surveys.admin.response"}}
  >
    <:body>
      <div class="survey-response-modal__header">
        <DUserInfo @user={{@model.response.user}} />
        <DRelativeDate @date={{@model.response.submitted_at}} />
      </div>
      <dl class="survey-response-modal__answers">
        {{#each @model.fields as |field|}}
          <dt>{{trustHTML field.question}}</dt>
          <dd>
            <AdminSurveyAnswer
              @answer={{get @model.response.answers field.id}}
              @field={{field}}
            />
          </dd>
        {{/each}}
      </dl>
    </:body>
  </DModal>
</template>;

export default AdminSurveyResponse;
