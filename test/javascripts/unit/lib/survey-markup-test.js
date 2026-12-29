import { getOwner } from "@ember/owner";
import { setupTest } from "ember-qunit";
import { module, test } from "qunit";
import { parseAsync } from "discourse/lib/text";
import {
  newQuestion,
  oneLine,
} from "discourse/plugins/discourse-surveys/lib/survey-draft";
import {
  readSurvey,
  writeSurvey,
} from "discourse/plugins/discourse-surveys/lib/survey-markup";

const README_COMPLETE = `[survey name=product-feedback title="Product feedback"]
[star question="How would you rate setup?" key=setup]
[/star]
[textarea question="Why was your rating low?" key=setup_reason show-if=setup:lte:2]
[/textarea]
[number question="How likely are you to recommend us?" key=recommend min=0 max=10]
[/number]
[radio question="How did you hear about us?" key=source]
- Search engine
- Social media
- A friend
[/radio]
[checkbox question="Which features matter most to you?" key=features]
- Speed
- Security
- Price
[/checkbox]
[dropdown question="How often do you use the product?" key=frequency]
- Daily
- Weekly
- Rarely
[/dropdown]
[thumbs question="Would you buy again?" key=again]
[/thumbs]
[textarea question="Anything else?" key=comments required=false class=large-textarea]
[/textarea]
[/survey]`;

const HAND_WRITTEN = `[survey name="awesome-survey" title='Tell us "everything"']

[radio question="Which **language** do you prefer?" required="true"]
1. :cat: JavaScript
2. [Ruby](https://www.ruby-lang.org)
[/radio]

[star key="setup" question="How would you rate setup?"]
[/star]
[number question="And the docs?" key=docs min="0" max="10"]
[/number]
[textarea show-if="docs:lt:5" question="What is missing from the docs?" class="wide" required="false"]
[/textarea]
[textarea show-if="setup:lte:2" question="Why was your rating low?"]
[/textarea]

[/survey]`;

const HAND_WRITTEN_REWRITTEN = `[survey name=awesome-survey title='Tell us "everything"']
[radio question="Which **language** do you prefer?" key=which_language_do_you_prefer]
- :cat: JavaScript
- [Ruby](https://www.ruby-lang.org)
[/radio]
[star question="How would you rate setup?" key=setup]
[/star]
[textarea question="Why was your rating low?" key=why_was_your_rating_low show-if=setup:lte:2]
[/textarea]
[number question="And the docs?" key=docs min=0 max=10]
[/number]
[textarea question="What is missing from the docs?" key=what_is_missing_from_the_docs show-if=docs:lt:5 required=false class=wide]
[/textarea]
[/survey]`;

const SIMPLE_SURVEY = `[survey]
[star question="Rate" key=rate]
[/star]
[/survey]`;

// Each of these broke a survey, or one of its attributes, when a writer pasted
// values into markup unchecked. The second entry is the text as it is stored,
// when that differs from what was typed.
const HOSTILE = [
  ["Say \"hi\" and 'single' and “curly”"],
  ["ends with ]"],
  ["> looks like a quote", "\\> looks like a quote"],
  ["# looks like a heading", "\\# looks like a heading"],
  ["- looks like a list", "\\- looks like a list"],
  ["1. looks numbered", "1\\. looks numbered"],
  ["```", "\\```"],
  ["  two\nlines  ", "two lines"],
  ["[link](https://example.com) **bold** :tada:"],
  ["[/survey]"],
];

// As a choice, each of these opens a block inside the survey.
const BLOCKS = [
  "[star question=x]Rate[/star]",
  "[quote]quoted[/quote]",
  "<div>html</div>",
];

function question(type, attributes = {}) {
  return { ...newQuestion(type), ...attributes };
}

function draftWith(text, choice = text) {
  return {
    title: text,
    extras: {},
    readKeys: [],
    questions: [
      question("star", {
        text,
        followUps: [
          {
            when: { op: "lte", value: 2 },
            question: question("textarea", { text: "Why?" }),
          },
        ],
      }),
      question("radio", { text: "Pick one", choices: [choice, "Plain"] }),
    ],
  };
}

async function attributeValues(markup, pattern) {
  return (await parseAsync(markup))
    .filter((token) => token.nesting === 1)
    .flatMap((token) => token.attrs ?? [])
    .filter(([name]) => pattern.test(name))
    .map(([, value]) => value);
}

const optionIds = (markup) => attributeValues(markup, /option-id$/);
const storedIds = (markup) => attributeValues(markup, /(field|option)-id$/);

module("Unit | Lib | survey-markup", function (hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    getOwner(this).lookup("service:site-settings").surveys_enabled = true;
  });

  test("writes the complete example of the README back byte for byte", async function (assert) {
    const read = await readSurvey(README_COMPLETE);
    const written = await writeSurvey(read.draft);

    assert.false(read.unsupported, "the builder can hold all of it");
    assert.strictEqual(written.markup, README_COMPLETE, "nothing changed");
  });

  test("rewrites a hand-written survey without changing what it asks", async function (assert) {
    const read = await readSurvey(`Intro\n\n${HAND_WRITTEN}\n\nOutro`);
    const { markup } = await writeSurvey(read.draft);

    assert.strictEqual(read.source, HAND_WRITTEN, "the block is found as is");
    assert.false(read.unsupported, "the builder can hold all of it");
    assert.strictEqual(
      markup,
      HAND_WRITTEN_REWRITTEN,
      "follow-ups move under their source and unkeyed questions get a key"
    );
    assert.deepEqual(
      await optionIds(markup),
      await optionIds(HAND_WRITTEN),
      "the choices keep the ids their answers are stored under"
    );
  });

  test("returns null without a survey and flags unsupported markup", async function (assert) {
    assert.strictEqual(await readSurvey("Just a post"), null);

    const unsupported = [
      [
        "a survey duplicated in a fenced example",
        `~~~\n${SIMPLE_SURVEY}\n~~~\n\n${SIMPLE_SURVEY}`,
      ],
      [
        "text between questions",
        "[survey]\nHello\n[star question=a]\n[/star]\n[/survey]",
      ],
      [
        "a rule that names no earlier rating",
        "[survey]\n[textarea question=a show-if=later:lte:2]\n[/textarea]\n[star question=b key=later]\n[/star]\n[/survey]",
      ],
      [
        "a rule outside the range of its source",
        "[survey]\n[star question=a key=a]\n[/star]\n[textarea question=b show-if=a:lte:9]\n[/textarea]\n[/survey]",
      ],
      [
        "duplicate question keys",
        "[survey]\n[star question=a key=dup]\n[/star]\n[star question=b key=dup]\n[/star]\n[/survey]",
      ],
      [
        "a question inside a choice",
        "[survey]\n[radio question=a]\n- [star question=b]Rate[/star]\n[/radio]\n[/survey]",
      ],
      [
        "a choice that is more than a line of text",
        "[survey]\n[radio question=a]\n- one\n  - nested\n[/radio]\n[/survey]",
      ],
    ];

    for (const [name, markup] of unsupported) {
      assert.true((await readSurvey(markup)).unsupported, name);
    }
  });

  test("escapes and round-trips hostile text safely", async function (assert) {
    for (const [typed, stored = typed] of HOSTILE) {
      const { markup } = await writeSurvey(draftWith(typed));
      const read = await readSurvey(markup);
      const [rating, choice] = read.draft.questions;

      assert.strictEqual(
        read.source,
        markup,
        `${JSON.stringify(typed)} stays one block`
      );
      assert.false(
        read.unsupported,
        `${JSON.stringify(typed)} stays supported`
      );
      assert.strictEqual(
        read.draft.title,
        oneLine(typed),
        `${JSON.stringify(typed)} keeps its title`
      );
      assert.deepEqual(
        [rating.text, choice.choices],
        [stored, [stored, "Plain"]],
        `${JSON.stringify(typed)} preserves question and choice text`
      );
      assert.strictEqual(rating.followUps.length, 1);
      assert.strictEqual((await storedIds(markup)).length, 5);
      assert.strictEqual((await writeSurvey(read.draft)).markup, markup);
    }
  });

  test("refuses block-opening markup as a choice", async function (assert) {
    for (const text of BLOCKS) {
      assert.deepEqual(
        (await writeSurvey(draftWith("Rate", text))).rejected,
        [{ path: "questions.1.choices.0", code: "not_plain_text" }],
        `${JSON.stringify(text)} is rejected as a choice`
      );

      const { markup } = await writeSurvey(draftWith(text, "Fine"));
      assert.strictEqual(
        (await storedIds(markup)).length,
        5,
        `${JSON.stringify(text)} adds nothing as a title or question`
      );
    }
  });

  test("never gives a deleted question's key to a new one", async function (assert) {
    const { draft } = await readSurvey(`[survey]
[star question="服务如何？" key=q]
[/star]
[/survey]`);
    draft.questions = [question("star", { text: "价格如何？" })];

    const { markup } = await writeSurvey(draft);

    assert.strictEqual(
      (await readSurvey(markup)).draft.questions[0].key,
      "q_2",
      "the new question can't inherit the deleted one's answers"
    );
  });
});
