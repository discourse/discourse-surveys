import { fn } from "@ember/helper";
import { optionalRequire } from "discourse/lib/utilities";
import DReorderableList from "discourse/ui-kit/d-reorderable-list";
import { i18n } from "discourse-i18n";

const INDEX = "@index";
const label = (index) =>
  i18n("discourse_surveys.builder.choice", { number: index + 1 });
const move = (onChange, { proposedToItems }) => onChange(proposedToItems);
const remove = (choices, onChange, choice, index) =>
  onChange(choices.filter((_, i) => i !== index));
const canRemove = (choices, minimum) => choices.length > minimum;
const add = (choices, newChoice, onChange) =>
  onChange([...choices, newChoice()]);

// Older cores have the reorderable control but no form definition editor.
const LocalChoiceList = <template>
  <@form.Fieldset @title={{@title}}>
    <DReorderableList
      @items={{@choices}}
      @key={{INDEX}}
      @label={{@labelFor}}
      @onMove={{fn move @onChange}}
      @onRemove={{fn remove @choices @onChange}}
      @removable={{fn canRemove @choices @minimum}}
    >
      <:row as |choice row|>
        {{yield choice row.index (label row.index)}}
      </:row>
    </DReorderableList>
  </@form.Fieldset>
  <@form.Actions>
    <@form.Button
      class="btn-default"
      @action={{fn add @choices @newChoice @onChange}}
      @icon="plus"
      @label="discourse_surveys.builder.add_choice"
    />
  </@form.Actions>
</template>;

export default optionalRequire(
  "discourse/components/form-definition-editor",
  "ChoiceList"
) || LocalChoiceList;
