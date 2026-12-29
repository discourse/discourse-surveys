import { apiInitializer } from "discourse/lib/api";
import { openSurveyBuilder } from "../components/survey-builder/modal";
import richEditorExtension, {
  cancelPendingSurveyBuilder,
} from "../lib/rich-editor-extension";

export default apiInitializer((api) => {
  const modal = api.container.lookup("service:modal");
  const siteSettings = api.container.lookup("service:site-settings");

  api.onAppEvent("composer:closed", cancelPendingSurveyBuilder);

  api.addComposerToolbarPopupMenuOption({
    name: "survey-builder",
    icon: "list-check",
    label: "discourse_surveys.builder.title",
    condition: () =>
      siteSettings.surveys_enabled && api.getCurrentUser()?.can_create_survey,
    action: (toolbarEvent) => {
      if (toolbarEvent.commands?.editSurvey) {
        return toolbarEvent.commands.editSurvey();
      }
      return openSurveyBuilder(modal, {
        text: toolbarEvent.getText(),
        onSave: (markup, previous) =>
          previous
            ? toolbarEvent.replaceText(previous, markup)
            : toolbarEvent.insertBlock(markup),
      });
    },
  });

  api.registerRichEditorExtension(richEditorExtension);
});
