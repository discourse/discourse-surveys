import { getOwner } from "@ember/owner";
import DModal from "discourse/ui-kit/d-modal";
import DModalCancel from "discourse/ui-kit/d-modal-cancel";
import { i18n } from "discourse-i18n";
import { emptyDraft } from "../../lib/survey-draft";
import { readSurvey } from "../../lib/survey-markup";
import SurveyBuilderEditor from "./editor";

/**
 * Opens the builder on the survey in `text`, or on a new survey when it has
 * none, and calls `onSave` with verified markup or an empty string for removal.
 * `previous` is the block that markup replaces, or null for a new survey.
 *
 * @param {import("discourse/services/modal").default} modal
 * @param {Object} options
 * @param {string} options.text Markdown that may hold a survey.
 * @param {(markup: string, previous: string|null) => void} options.onSave
 */
export async function openSurveyBuilder(modal, { text, onSave }) {
  const read = await readSurvey(text);

  if (read?.unsupported) {
    getOwner(modal)
      .lookup("service:dialog")
      .alert(i18n("discourse_surveys.builder.unsupported"));
    return;
  }

  modal.show(SurveyBuilderModal, {
    model: {
      draft: read?.draft ?? emptyDraft(),
      isNew: !read,
      onSave: (markup) => onSave(markup, read?.source ?? null),
    },
  });
}

const SurveyBuilderModal = <template>
  <SurveyBuilderEditor
    @model={{@model}}
    @onSaved={{@closeModal}}
    as |Body Actions|
  >
    <DModal
      class="survey-builder"
      @closeModal={{@closeModal}}
      @inline={{@inline}}
      @submitOnEnter={{false}}
      @title={{i18n
        (if
          @model.isNew
          "discourse_surveys.builder.title"
          "discourse_surveys.builder.edit"
        )
      }}
    >
      <:body>
        <Body />
      </:body>

      <:footer>
        <Actions>
          <DModalCancel @close={{@closeModal}} />
        </Actions>
      </:footer>
    </DModal>
  </SurveyBuilderEditor>
</template>;

export default SurveyBuilderModal;
