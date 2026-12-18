import { waitFor } from "@ember/test-helpers";
import { module, test } from "qunit";
import {
  registerRichEditorExtension,
  resetRichEditorExtensions,
} from "discourse/lib/composer/rich-editor-extensions";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import {
  setupRichEditor,
  testMarkdown,
} from "discourse/tests/helpers/rich-editor-helper";
import richEditorExtension from "discourse/plugins/discourse-surveys/lib/rich-editor-extension";

const FOLLOW_UP = `[survey name=feedback]
[star question="How would you rate setup?" key=setup]
[/star]
[textarea question="Why was your rating low?" key=why show-if=setup:lte:2]
[/textarea]
[/survey]`;

const HAND_WRITTEN = `[survey name="product-feedback" title="Product Feedback Survey"]

[radio question="How did you hear about us?"]
- Search engine
- Social media
[/radio]

[number question="How likely are you to recommend us? (1-10)" min="1" max="10"]
[/number]

[textarea question="Any additional comments?" required="false"]
[/textarea]

[/survey]`;

const quoted = (markdown) =>
  markdown
    .split("\n")
    .map((line) => `> ${line}`)
    .join("\n");

const indented = (markdown) => markdown.replaceAll("\n", "\n  ");

module(
  "Integration | Component | prosemirror-editor - survey extension",
  function (hooks) {
    setupRenderingTest(hooks);

    hooks.beforeEach(async function () {
      this.siteSettings.surveys_enabled = true;

      await resetRichEditorExtensions();
      registerRichEditorExtension(richEditorExtension);
    });

    [
      ["a survey with a follow-up", FOLLOW_UP],
      ["a hand-written survey with blank lines", HAND_WRITTEN],
      ["a survey between paragraphs", `Before\n\n${FOLLOW_UP}\n\nAfter`],
      ["a quoted survey", quoted(FOLLOW_UP)],
      ["a survey in a list item", `* item\n\n  ${indented(FOLLOW_UP)}`],
    ].forEach(([name, markdown]) => {
      test(`keeps ${name} as one block with its markup unchanged`, async function (assert) {
        await testMarkdown(
          assert,
          markdown,
          () =>
            assert
              .dom(".ProseMirror .composer-survey-node")
              .exists({ count: 1 }, "the survey is one block"),
          markdown
        );
      });
    });

    test("shows what the survey asks", async function (assert) {
      await setupRichEditor(assert, FOLLOW_UP.replace("]", ' title="Setup"]'));
      await waitFor(".survey-composer-preview__question");

      assert.dom(".survey-composer-preview__title").hasText("Setup");
      assert.dom(".survey-composer-preview__count").hasText("2 questions");
      assert
        .dom(".survey-composer-preview__question.--follow-up")
        .hasText(
          "Why was your rating low? Asked when “How would you rate setup?” is at most 2",
          "a follow-up says when it is asked"
        );
    });
  }
);
