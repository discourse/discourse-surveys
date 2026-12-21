import Component from "@glimmer/component";
import { uniqueId } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import didInsert from "@ember/render-modifiers/modifiers/did-insert";
import { service } from "@ember/service";
import DButton from "discourse/ui-kit/d-button";
import SurveyBuilderEditor, { SurveyBuilderSave } from "./editor";
import { focusField } from "./question";

const stopPropagation = (event) => event.stopPropagation();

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
    if (!this.composer.disableSubmit) {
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
      {{on "keydown" stopPropagation}}
      {{on "keyup" stopPropagation}}
    >
      {{#let (uniqueId) @options.model as |formId model|}}
        <SurveyBuilderEditor id={{formId}} @model={{model}} />
        <div class="survey-builder__actions">
          <SurveyBuilderSave @formId={{formId}} @isNew={{model.isNew}} />
          <DButton
            class="btn-flat survey-builder__cancel"
            @action={{@options.cancel}}
            @label="cancel"
          />
        </div>
      {{/let}}
    </div>
  </template>
}
