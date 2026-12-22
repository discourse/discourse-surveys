import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import { action } from "@ember/object";

export default class SurveyTextarea extends Component {
  @action
  changed(e) {
    const value = e.target.value.replace(/[\u200B-\u200D\uFEFF]/, "");
    this.args.toggleValue({
      value,
      fieldId: this.args.field.digest,
    });
  }

  <template>
    <span>
      <textarea
        aria-describedby={{@errorId}}
        aria-invalid={{if @invalid "true"}}
        aria-labelledby="survey-question-{{@postId}}-{{@field.digest}}"
        {{on "input" this.changed}}
      ></textarea>
    </span>
  </template>
}
