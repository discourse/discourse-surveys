import Component from "@glimmer/component";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { openSurveyBuilder } from "../../components/survey-builder/modal";
import { openInlineSurveyBuilder } from "../../lib/rich-editor-extension";

export default class SurveysAdminPluginActions extends Component {
  @service appEvents;
  @service composer;
  @service currentUser;
  @service modal;
  @service siteSettings;

  get canCreateSurvey() {
    return Boolean(
      this.siteSettings.surveys_enabled && this.currentUser?.can_create_survey
    );
  }

  @action
  async newSurvey() {
    const previousModel = this.composer.model;
    const hadDirtyDraft = Boolean(previousModel?.replyDirty);

    await this.composer.openNewTopic();

    if (
      !this.composer.visible ||
      !this.composer.model?.creatingTopic ||
      (hadDirtyDraft && this.composer.model === previousModel)
    ) {
      return;
    }

    if (this.currentUser?.useRichEditor) {
      openInlineSurveyBuilder();
      return;
    }

    await openSurveyBuilder(this.modal, {
      text: this.composer.model.reply,
      onSave: (markup, previous) =>
        previous
          ? this.appEvents.trigger("composer:replace-text", previous, markup)
          : this.appEvents.trigger("composer:insert-block", markup),
    });
  }

  <template>
    {{#if this.canCreateSurvey}}
      <@actions.Primary
        class="discourse-surveys-admin__new-survey"
        ...attributes
        @action={{this.newSurvey}}
        @label="discourse_surveys.admin.new_survey"
      />
    {{/if}}
  </template>
}
