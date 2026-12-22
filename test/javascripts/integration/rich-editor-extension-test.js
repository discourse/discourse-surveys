import { click, fillIn, waitFor } from "@ember/test-helpers";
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

const HAND_WRITTEN = `[survey name="product-feedback"]

[textarea question="Any additional comments?"]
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

    hooks.afterEach(async function () {
      await resetRichEditorExtensions();
    });

    [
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

    [
      ["a quote", "> A quoted introduction", ".ProseMirror > blockquote"],
      ["a code block", "```\nconst x = 1;\n```", ".ProseMirror > pre"],
    ].forEach(([name, markdown, selector]) => {
      test(`inserts a new survey after ${name} without splitting it`, async function (assert) {
        let editor;
        await setupRichEditor(assert, markdown, {
          onSetup: (textManipulation) => (editor = textManipulation),
        });

        const { state, dispatch } = editor.view;
        let innerPos;
        state.doc.descendants((node, pos) => {
          if (innerPos === undefined && node.isText) {
            innerPos = pos + 1;
          }
        });
        dispatch(
          state.tr.setSelection(
            state.selection.constructor.near(state.doc.resolve(innerPos))
          )
        );

        editor.commands.editSurvey();
        await waitFor(".survey-builder.--inline");
        await click('.survey-builder__add-type[data-question-type="thumbs"]');
        await fillIn('[data-name="questions.0.text"] input', "Useful?");
        await click(".survey-builder__save");
        await waitFor(".composer-survey-node");

        assert
          .dom(`${selector} ~ .composer-survey-node`)
          .exists({ count: 1 }, `${name} stays intact before the survey`);
        assert.dom(selector).exists({ count: 1 });
      });
    });
  }
);
