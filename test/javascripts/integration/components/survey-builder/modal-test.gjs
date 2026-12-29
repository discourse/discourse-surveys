import {
  click,
  find,
  render,
  settled,
  triggerKeyEvent,
  waitFor,
} from "@ember/test-helpers";
import { module, test } from "qunit";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import formKit from "discourse/tests/helpers/form-kit-helper";
import {
  moveViaChord,
  rowSelector,
} from "discourse/tests/helpers/ui-kit/reorderable-list-helper";
import SurveyBuilderModal from "discourse/plugins/discourse-surveys/components/survey-builder/modal";
import { emptyDraft } from "discourse/plugins/discourse-surveys/lib/survey-draft";
import { readSurvey } from "discourse/plugins/discourse-surveys/lib/survey-markup";

const noop = () => {};
const PREVIEW = ".survey-builder__preview";

async function renderBuilder(draft = emptyDraft()) {
  const saved = [];
  const model = {
    draft,
    isNew: draft.questions.length === 0,
    onSave: (markup) => saved.push(markup),
  };

  await render(
    <template>
      <SurveyBuilderModal
        @closeModal={{noop}}
        @inline={{true}}
        @model={{model}}
      />
    </template>
  );

  return saved;
}

const addQuestion = (type) =>
  click(`.survey-builder__add-type[data-question-type="${type}"]`);

module("Integration | Component | SurveyBuilder | Modal", function (hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function () {
    this.siteSettings.surveys_enabled = true;
  });

  test("builds a rating with a follow-up and a choice question", async function (assert) {
    const saved = await renderBuilder();
    const form = formKit();

    await addQuestion("star");

    assert
      .dom('[data-name="questions.0.text"] input')
      .isFocused("a new question is ready to be typed");

    await form.field("questions.0.text").fillIn("How easy was setup?");
    await click(".survey-builder-question__add-follow-up");

    assert
      .dom(".survey-builder-rule__operator select")
      .hasValue("lte", "a follow-up starts as “at most”");
    assert.dom(".survey-builder-rule__value select").hasValue("2", "two stars");
    assert
      .form()
      .field("questions.0.followUps.0.question.type")
      .hasValue("textarea", "with a long text answer");

    await form
      .field("questions.0.followUps.0.question.text")
      .fillIn("What got in the way?");

    await addQuestion("radio");
    await form.field("questions.1.text").fillIn("Which device do you use?");
    await form.field("questions.1.choices.0").fillIn("Desktop");
    await triggerKeyEvent(
      '[data-name="questions.1.choices.0"] input',
      "keydown",
      "Enter"
    );

    assert
      .dom('[data-name="questions.1.choices.1"] input')
      .isFocused("Enter moves to the next empty choice");
    assert
      .dom(".survey-builder-question__choice")
      .exists({ count: 2 }, "without adding another");

    await form.field("questions.1.choices.1").fillIn("Phone");
    await triggerKeyEvent(
      '[data-name="questions.1.choices.1"] input',
      "keydown",
      "Enter"
    );

    assert
      .dom('[data-name="questions.1.choices.2"] input')
      .isFocused("Enter in a choice adds the next one");

    assert
      .dom(`${PREVIEW} .field-question`)
      .exists({ count: 2 }, "the preview hides the follow-up at first");

    await click(`${PREVIEW} .field-star label[for$="-2"]`);
    assert
      .dom(`${PREVIEW} .field-question`)
      .exists({ count: 3 }, "two stars show it");

    await click(`${PREVIEW} .field-star label[for$="-4"]`);
    assert
      .dom(`${PREVIEW} .field-question`)
      .exists({ count: 2 }, "four stars hide it again");

    await click(".survey-builder__save");

    assert.deepEqual(
      saved,
      [
        `[survey]
[star question="How easy was setup?" key=how_easy_was_setup]
[/star]
[textarea question="What got in the way?" key=what_got_in_the_way show-if=how_easy_was_setup:lte:2]
[/textarea]
[radio question="Which device do you use?" key=which_device_do_you_use]
- Desktop
- Phone
[/radio]
[/survey]`,
      ],
      "the survey is saved as markup, keys included"
    );
  });

  test("a narrow editor switches to preview and preserves the draft on resize", async function (assert) {
    await renderBuilder();
    const body = find(".survey-builder .d-modal__body");
    const toggle = ".survey-builder__toggle-preview";
    body.style.width = "22rem";
    await waitFor(toggle);

    assert.dom(toggle).isDisabled();
    assert.dom(PREVIEW).doesNotExist();

    await addQuestion("star");
    await formKit().field("questions.0.text").fillIn("How easy was setup?");
    await click(toggle);

    assert.dom(".survey-builder__editor").isNotVisible();
    assert.dom(PREVIEW).includesText("How easy was setup?");
    assert.strictEqual(
      find(PREVIEW).closest("form"),
      null,
      "preview sits outside the builder form"
    );

    body.style.width = "52rem";
    await waitFor(toggle, { count: 0 });
    assert.dom(".survey-builder__editor").isVisible();
    assert.dom(PREVIEW).includesText("How easy was setup?");

    body.style.width = "22rem";
    await waitFor(toggle);
    assert.dom(PREVIEW).doesNotExist();
    assert
      .dom('[data-name="questions.0.text"] input')
      .hasValue("How easy was setup?");
  });

  test("a follow-up can only be added to a question with a scale", async function (assert) {
    await renderBuilder();
    const form = formKit();

    await addQuestion("textarea");
    assert
      .dom(".survey-builder-question__add-follow-up")
      .doesNotExist("a text question has nothing to compare");

    await form.field("questions.0.type").select("number");
    await click(".survey-builder-question__add-follow-up");
    await form.field("questions.0.followUps.0.when.op").select("lt");

    assert
      .dom(".survey-builder-rule__value option")
      .exists({ count: 9 }, "“less than” leaves out the lowest number");
    assert.deepEqual(
      await form.field("questions.0.type").options(),
      ["star", "number"],
      "a question with a follow-up keeps a scale"
    );
  });

  test("a wide scale takes a typed follow-up threshold", async function (assert) {
    const saved = await renderBuilder();
    const form = formKit();
    const followUp = "questions.0.followUps.0";

    await addQuestion("number");
    await form.field("questions.0.text").fillIn("Seats");
    await form.field("questions.0.min").fillIn("0");
    await form.field("questions.0.max").fillIn("10000");
    await click(".survey-builder-question__add-follow-up");
    await form.field(`${followUp}.question.text`).fillIn("Which plan?");
    await form.field(`${followUp}.when.op`).select("gt");

    assert
      .dom(".survey-builder-rule__value input")
      .hasAttribute("max", "9999", "a higher answer must be possible");
    await form.field(`${followUp}.when.value`).fillIn("10000");
    await click(".survey-builder__save");
    assert.deepEqual(saved, [], "an unreachable threshold blocks saving");

    await form.field(`${followUp}.when.value`).fillIn("5000");
    await click(".survey-builder__save");
    assert.true(
      saved[0].includes("show-if=seats:gt:5000"),
      "the typed threshold is saved"
    );
  });

  test("a follow-up can have a follow-up of its own", async function (assert) {
    const saved = await renderBuilder();
    const form = formKit();
    const followUp = "questions.0.followUps.0";

    await addQuestion("star");
    await form.field("questions.0.text").fillIn("Rate setup");
    await click(".survey-builder-question__add-follow-up");
    await form.field(`${followUp}.question.text`).fillIn("Rate the docs");
    await form.field(`${followUp}.question.type`).select("number");
    await click(
      `[data-question-path="${followUp}.question"] .survey-builder-question__add-follow-up`
    );
    await form
      .field(`${followUp}.question.followUps.0.question.text`)
      .fillIn("What is missing?");
    await form.field(`${followUp}.question.followUps.0.when.value`).select("6");
    await click(".survey-builder__save");

    assert.deepEqual(
      saved[0].match(/show-if=\S+/g),
      ["show-if=rate_setup:lte:2]", "show-if=rate_the_docs:lte:6]"],
      "each rule points at the question it sits under"
    );
  });

  test("pasting several lines into a choice makes several choices", async function (assert) {
    const saved = await renderBuilder();

    await addQuestion("checkbox");
    await formKit().field("questions.0.text").fillIn("Pick any");

    const paste = new ClipboardEvent("paste", {
      clipboardData: new DataTransfer(),
      bubbles: true,
      cancelable: true,
    });
    paste.clipboardData.setData("text", "Speed\nSecurity\n\nPrice\n");
    find('[data-name="questions.0.choices.0"] input').dispatchEvent(paste);
    await settled();
    await click(".survey-builder__save");

    assert.deepEqual(
      saved[0].match(/^- .*$/gm),
      ["- Speed", "- Security", "- Price"],
      "each line is a choice"
    );
  });

  test("moving and removing choices updates the saved list", async function (assert) {
    const { draft } = await readSurvey(`[survey]
[radio question=Device]
- Desktop
- Tablet
- Phone
[/radio]
[/survey]`);
    const saved = await renderBuilder(draft);

    await moveViaChord("2", "top");
    await click(`${rowSelector("1")} .d-reorderable-list__remove`);
    await click(".survey-builder__save");

    assert.deepEqual(
      saved[0].match(/^- .*$/gm),
      ["- Phone", "- Tablet"],
      "removal uses the new order"
    );
  });

  test("names what is missing instead of saving", async function (assert) {
    const saved = await renderBuilder();

    await addQuestion("dropdown");
    await click(".survey-builder__save");

    assert.deepEqual(saved, [], "nothing is saved");
    assert
      .form()
      .field("questions.0.text")
      .hasError("Write the question.", "the blank question says so");
    assert
      .form()
      .field("questions.0.choices.0")
      .hasError("Add at least one choice.", "and so does the empty list");

    await formKit().field("questions.0.text").fillIn("Pick one");
    await formKit().field("questions.0.choices.0").fillIn("A");
    await click(".survey-builder__save");

    assert.strictEqual(saved.length, 1, "it saves once the problems are gone");
  });

  test("questions can be moved and removed", async function (assert) {
    const saved = await renderBuilder();
    const form = formKit();

    for (const [index, text] of ["First", "Second", "Third"].entries()) {
      await addQuestion("thumbs");
      await form.field(`questions.${index}.text`).fillIn(text);
    }

    await click(
      '[data-question-path="questions.2"] .survey-builder-question__move-up'
    );
    await click(
      '[data-question-path="questions.0"] .survey-builder-question__remove'
    );
    await click(".survey-builder__save");

    assert.deepEqual(
      saved[0].match(/question=\w+/g),
      ["question=Third", "question=Second"],
      "the survey keeps the order the author left"
    );
  });

  test("rewording a question keeps its key and optional setting", async function (assert) {
    const { draft } = await readSurvey(`[survey name=feedback]
[star question="How would you rate setup?" key=setup]
[/star]
[textarea question="Why was your rating low?" key=why show-if=setup:lte:2 required=false]
[/textarea]
[/survey]`);
    const saved = await renderBuilder(draft);
    const requirement =
      '[data-question-path="questions.0"] .survey-builder-question__requirement';

    assert
      .dom(".survey-builder__save")
      .hasText("Update survey", "an existing survey is updated");
    assert
      .dom(".survey-builder-question.--follow-up")
      .exists({ count: 1 }, "the follow-up comes back under its source");
    assert
      .dom(
        '[data-question-path="questions.0.followUps.0.question"] .survey-builder-question__requirement'
      )
      .hasAttribute("aria-pressed", "false", "the saved follow-up is optional");
    assert
      .dom(requirement)
      .hasAttribute("aria-pressed", "true", "required by default");

    await click(requirement);
    await formKit().field("questions.0.text").fillIn("How was the setup?");
    await click(".survey-builder__save");

    assert.deepEqual(saved, [
      `[survey name=feedback]
[star question="How was the setup?" key=setup required=false]
[/star]
[textarea question="Why was your rating low?" key=why show-if=setup:lte:2 required=false]
[/textarea]
[/survey]`,
    ]);
  });
});
