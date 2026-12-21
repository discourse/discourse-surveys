import Component from "@glimmer/component";
import { action } from "@ember/object";
import didInsert from "@ember/render-modifiers/modifiers/did-insert";
import { service } from "@ember/service";
import DButton from "discourse/ui-kit/d-button";
import SurveyBuilderEditor from "./editor";
import { focusField } from "./question";

export default class InlineSurveyBuilder extends Component {
  @service composer;

  #disabledSubmit = false;

  willDestroy() {
    super.willDestroy(...arguments);
    if (this.#disabledSubmit) {
      this.composer.disableSubmit = false;
    }
  }

  @action
  setup() {
    if (!this.composer._disableSubmit) {
      this.composer.disableSubmit = true;
      this.#disabledSubmit = true;
    }
    focusField("title");
  }

  <template>
    <div
      class="survey-builder --inline"
      contenteditable="false"
      ...attributes
      {{didInsert this.setup}}
    >
      <SurveyBuilderEditor @model={{@options.model}} as |Body Actions|>
        <Body />
        <div class="survey-builder__actions">
          <Actions>
            <DButton
              class="btn-flat survey-builder__cancel"
              @action={{@options.cancel}}
              @label="cancel"
            />
          </Actions>
        </div>
      </SurveyBuilderEditor>
    </div>
  </template>
}
