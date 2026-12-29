import { module, test } from "qunit";
import {
  emptyDraft,
  newFollowUp,
  newQuestion,
  problemsIn,
  ruleBounds,
  toPreviewSurvey,
  withKeys,
  withOperator,
} from "discourse/plugins/discourse-surveys/lib/survey-draft";

function question(type, attributes = {}) {
  return { ...newQuestion(type), ...attributes };
}

function draftOf(...questions) {
  return { ...emptyDraft(), questions };
}

const codes = (draft) =>
  problemsIn(draft).map(({ path, code }) => [path, code]);

module("Unit | Lib | survey-draft", function () {
  test("a new follow-up asks for the low end of its source", function (assert) {
    const { when, question: child } = newFollowUp(question("star"));

    assert.deepEqual(when, { op: "lte", value: 2 }, "at most 2 stars");
    assert.strictEqual(child.type, "textarea", "with a long text answer");
    assert.deepEqual(
      newFollowUp(question("number", { min: 0, max: 10 })).when,
      { op: "lte", value: 3 },
      "the threshold follows the range of a number question"
    );
    assert.deepEqual(
      newFollowUp(question("number", { min: 1.5, max: 10 })).when,
      { op: "lte", value: 4 },
      "a fractional minimum falls back to the default scale"
    );
    assert.deepEqual(
      newFollowUp(question("number", { min: 50, max: 10 })).when,
      { op: "lte", value: 4 },
      "a reversed range falls back to the default scale"
    );
  });

  test("rules only offer thresholds an answer can meet", function (assert) {
    const star = question("star");

    assert.deepEqual(ruleBounds(star, "lte"), { min: 1, max: 5 }, "any rating");
    assert.deepEqual(
      ruleBounds(star, "lt"),
      { min: 2, max: 5 },
      "none is below 1"
    );
    assert.deepEqual(
      ruleBounds(star, "gt"),
      { min: 1, max: 4 },
      "none is above 5"
    );
    assert.deepEqual(
      ruleBounds(question("number", { min: 5, max: 1 }), "eq"),
      null,
      "a source without a valid range offers nothing"
    );
    assert.deepEqual(
      withOperator({ op: "lte", value: 1 }, "lt", star),
      { op: "lt", value: 2 },
      "a new operator moves a threshold it cannot use"
    );
    assert.deepEqual(
      withOperator({ op: "lte", value: 0.5 }, "gt", star),
      { op: "gt", value: 0.5 },
      "a non-integer threshold is left for validation instead of clamped"
    );
  });

  test("keys come from the wording and never change", function (assert) {
    const read = (text, key = null) =>
      question("star", { text, key, origin: { text, key } });

    const keyed = withKeys(
      draftOf(
        question("star", { text: "How would you rate **setup**?" }),
        question("star", { text: "How would you rate setup?" }),
        question("textarea", { text: "为什么？" }),
        read("Kept as written", "Chosen-By_Hand"),
        read("Unkeyed and untouched"),
        { ...read("Unkeyed, then reworded"), text: "Reworded" },
        {
          ...read("Unkeyed, reworded, with a follow-up"),
          text: "Reworded source",
          followUps: [newFollowUp(question("star"))],
        }
      )
    );

    assert.deepEqual(
      keyed.questions.map((item) => item.key),
      [
        "how_would_you_rate_setup",
        "how_would_you_rate_setup_2",
        "q",
        "Chosen-By_Hand",
        "unkeyed_and_untouched",
        null,
        "reworded_source",
      ],
      "new and untouched questions get a unique key, a reworded one waits"
    );
    assert.deepEqual(withKeys(keyed), keyed, "a second pass changes nothing");
  });

  test("names what stops a draft from being written", function (assert) {
    assert.deepEqual(codes(emptyDraft()), [["questions", "no_questions"]]);

    const source = question("number", {
      text: "Score",
      min: 5,
      max: 3,
      followUps: [
        {
          when: { op: "lt", value: 1 },
          question: question("textarea", { text: " score " }),
        },
      ],
    });

    assert.deepEqual(
      codes(
        draftOf(
          source,
          question("star", { text: "  " }),
          question("radio", { text: "Pick", choices: ["A", " a", "A", ""] }),
          question("dropdown", { text: "Choose", choices: ["", null] }),
          question("star", {
            text: "Stars",
            followUps: [
              {
                when: { op: "gt", value: 5 },
                question: question("thumbs", { text: "Sure?" }),
              },
            ],
          })
        )
      ),
      [
        ["questions.0.min", "invalid_range"],
        ["questions.0.followUps.0.when.value", "rule_out_of_range"],
        ["questions.1.text", "blank_question"],
        ["questions.2.choices.2", "duplicate_choice"],
        ["questions.3.choices.0", "too_few_choices"],
        ["questions.4.followUps.0.when.value", "rule_out_of_range"],
      ]
    );

    assert.deepEqual(
      codes(
        draftOf(
          question("star", { text: "Same" }),
          question("thumbs", { text: "Same " })
        )
      ),
      [["questions.1.text", "duplicate_question"]],
      "two questions cannot share a wording"
    );
  });

  test("number bounds must fit the database columns before preview", function (assert) {
    for (const value of [-2147483649, 2147483648, 1e16]) {
      const draft = draftOf(
        question("number", { text: "Score", min: value, max: value })
      );

      assert.deepEqual(
        codes(draft),
        [["questions.0.min", "invalid_range"]],
        `rejects ${value} even for a single choice`
      );
      const [{ min, max }] = toPreviewSurvey(draft).fields;
      assert.deepEqual([min, max], [1, 10], "previews the default range");
    }
  });

  test("the preview shows a follow-up through the survey's own rules", function (assert) {
    const source = question("star", {
      text: "Rate <b>setup</b>",
      followUps: [
        {
          when: { op: "lte", value: 2 },
          question: question("checkbox", {
            text: "Why?",
            required: false,
            choices: ["Slow", "", "Hard"],
          }),
        },
      ],
    });
    const survey = toPreviewSurvey({ ...draftOf(source), title: "Feedback" });
    const [parent, child] = survey.fields;

    assert.strictEqual(survey.title, "Feedback");
    assert.deepEqual(
      [parent.question, child.question],
      ["Rate &lt;b&gt;setup&lt;/b&gt;", "Why?"],
      "fields come in writing order with HTML escaped"
    );
    assert.strictEqual(parent.show_if, null);
    assert.strictEqual(
      child.show_if,
      `${parent.question_key}:lte:2`,
      "follow-up rule references its source"
    );
    assert.true(parent.response_required);
    assert.false(child.response_required);
    assert.deepEqual(
      child.options.map((option) => option.html),
      ["Slow", "Hard"],
      "blank choices are left out"
    );
    assert.true(child.is_multiple_choice);
  });
});
