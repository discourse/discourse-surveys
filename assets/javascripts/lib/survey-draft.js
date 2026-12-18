import { escapeExpression } from "discourse/lib/utilities";
import { QUESTION_TYPES } from "./discourse-markdown/survey";

/**
 * @typedef {keyof typeof QUESTION_TYPES} QuestionType
 * @typedef {keyof typeof import("./discourse-markdown/survey").SHOW_IF} Operator
 *
 * A rule is compared against the answer of the question it hangs under. It
 * holds no key: its place in the tree is the reference.
 * @typedef {{ op: Operator, value: number }} Rule
 *
 * @typedef {Object} Question
 * @property {QuestionType} type
 * @property {string} text One line of inline Markdown, exactly as stored.
 * @property {boolean} required
 * @property {string[]} choices Used when the type has `choices`.
 * @property {number|null} min Used when the type's scale is editable. Null
 *   means the type's default.
 * @property {number|null} max
 * @property {string|null} key Null until the first write. A key that was read
 *   from markup never changes, which is what keeps the answers.
 * @property {{ key: string|null, text: string }|null} origin What was read
 *   from markup. Null for a question created in the builder.
 * @property {FollowUp[]} followUps Used when the type has a `scale`.
 * @property {Object<string, string>} extras Attributes the builder does not
 *   edit, written back untouched.
 *
 * A follow-up is an edge, so a top-level question cannot carry a rule and a
 * follow-up cannot lack one.
 * @typedef {{ when: Rule, question: Question }} FollowUp
 *
 * @typedef {Object} SurveyDraft
 * @property {string} title
 * @property {Question[]} questions
 * @property {Object<string, string>} extras
 * @property {string[]} readKeys Every key the survey was read with. A new
 *   question never takes one, so a deleted question's answers can't move to it.
 *
 * @typedef {{ path: string, code: string }} Problem `path` is the form path of
 *   the field, such as `questions.0.followUps.1.when.value`.
 */

const KEY_LENGTH = 32;

/** The name of the survey `toPreviewSurvey` returns. */
export const PREVIEW_NAME = "survey";

/** @returns {SurveyDraft} */
export function emptyDraft() {
  return { title: "", questions: [], extras: {}, readKeys: [] };
}

/**
 * @param {QuestionType} type
 * @returns {Question}
 */
export function newQuestion(type) {
  return {
    type,
    text: "",
    required: true,
    choices: QUESTION_TYPES[type].choices ? ["", ""] : [],
    min: null,
    max: null,
    key: null,
    origin: null,
    followUps: [],
    extras: {},
  };
}

/**
 * A long-text follow-up asked for the lower third of the source's scale, which
 * is "at most 2" for stars.
 *
 * @param {Question} source
 * @returns {FollowUp}
 */
export function newFollowUp(source) {
  const { min, max } = scaleOf(source);

  return {
    when: { op: "lte", value: min + Math.floor((max - min) / 3) },
    question: newQuestion("textarea"),
  };
}

/**
 * The integer range a question's answer falls in, or null when its type has no
 * scale.
 *
 * @param {Question} question
 * @returns {{ min: number, max: number }|null}
 */
export function scaleOf(question) {
  const scale = QUESTION_TYPES[question.type].scale;

  if (!scale) {
    return null;
  }

  return scale.editable
    ? { min: question.min ?? scale.min, max: question.max ?? scale.max }
    : { min: scale.min, max: scale.max };
}

/**
 * The thresholds a rule on a source can use with an operator: the ones inside
 * the source's scale that at least one answer meets. Empty while the source
 * has no valid scale.
 *
 * @param {Question} source
 * @param {Operator} op
 * @returns {number[]}
 */
export function ruleValues(source, op) {
  const { scale } = QUESTION_TYPES[source.type];

  if (!scale || (scale.editable && !validRange(source, scale))) {
    return [];
  }

  const { min, max } = scaleOf(source);
  const first = op === "lt" ? min + 1 : min;
  const last = op === "gt" ? max - 1 : max;

  return Array.from(
    { length: Math.max(0, last - first + 1) },
    (_, index) => first + index
  );
}

/**
 * A rule with a new operator, its threshold moved to the nearest one that
 * operator can use.
 *
 * @param {Rule} rule
 * @param {Operator} op
 * @param {Question} source
 * @returns {Rule}
 */
export function withOperator(rule, op, source) {
  const values = ruleValues(source, op);

  if (values.length === 0) {
    return { ...rule, op };
  }

  return {
    op,
    value: Math.max(values[0], Math.min(values.at(-1), rule.value)),
  };
}

/**
 * Every question of a draft in writing order. A follow-up comes with the
 * question it follows, the rule that shows it and that rule's form path.
 *
 * @param {SurveyDraft} draft
 * @returns {Array<{ question: Question, path: string, parent: Question|null, when: Rule|null, rulePath: string|null }>}
 */
export function flatten(draft) {
  const entries = [];

  const visit = (
    question,
    path,
    parent = null,
    when = null,
    rulePath = null
  ) => {
    entries.push({ question, path, parent, when, rulePath });

    question.followUps.forEach((followUp, index) => {
      const edge = `${path}.followUps.${index}`;

      visit(
        followUp.question,
        `${edge}.question`,
        question,
        followUp.when,
        `${edge}.when`
      );
    });
  };

  draft.questions.forEach((question, index) =>
    visit(question, `questions.${index}`)
  );

  return entries;
}

/**
 * Gives a key to every question that needs one and has none. A key that
 * exists is never changed.
 *
 * A question that was read without a key gets one only while its wording is
 * unchanged, because the server matches a newly keyed question to its stored
 * answers by wording. A question with follow-ups always gets one: its rules
 * refer to it.
 *
 * @param {SurveyDraft} draft
 * @returns {SurveyDraft}
 */
export function withKeys(draft) {
  const taken = new Set([
    ...draft.readKeys,
    ...flatten(draft)
      .map(({ question }) => question.key)
      .filter(Boolean),
  ]);

  const keyed = (question) => {
    const reworded = question.origin && question.origin.text !== question.text;
    let { key } = question;

    if (!key && (!reworded || question.followUps.length > 0)) {
      key = uniqueKey(question.text, taken);
      taken.add(key);
    }

    return {
      ...question,
      key,
      followUps: question.followUps.map(({ when, question: child }) => ({
        when,
        question: keyed(child),
      })),
    };
  };

  return { ...draft, questions: draft.questions.map(keyed) };
}

/**
 * Everything that stops a draft from being written. Derived on each call, so
 * there is no validity flag to keep in step.
 *
 * @param {SurveyDraft} draft
 * @returns {Problem[]}
 */
export function problemsIn(draft) {
  if (draft.questions.length === 0) {
    return [{ path: "questions", code: "no_questions" }];
  }

  const problems = [];
  const texts = new Set();

  flatten(draft).forEach(({ question, path, parent, when, rulePath }) => {
    const type = QUESTION_TYPES[question.type];
    const text = oneLine(question.text);

    if (!text) {
      problems.push({ path: `${path}.text`, code: "blank_question" });
    } else if (texts.has(text)) {
      problems.push({ path: `${path}.text`, code: "duplicate_question" });
    }
    texts.add(text);

    if (type.choices) {
      problems.push(...choiceProblems(question, path));
    }

    if (type.scale?.editable && !validRange(question, type.scale)) {
      problems.push({ path: `${path}.min`, code: "invalid_range" });
    }

    if (when && !ruleValues(parent, when.op).includes(when.value)) {
      problems.push({ path: `${rulePath}.value`, code: "rule_out_of_range" });
    }
  });

  return problems;
}

/**
 * The draft in the shape the server sends a survey in, so the survey component
 * can render it with its real show-if logic. Text is escaped, not cooked.
 *
 * @param {SurveyDraft} draft
 * @returns {{ name: string, title: string, fields: Object[] }}
 */
export function toPreviewSurvey(draft) {
  const ids = new Map();

  const fields = flatten(draft).map(({ question, path, parent, when }) => {
    const type = QUESTION_TYPES[question.type];
    const id = `q${path.match(/\d+/g).join("-")}`;
    ids.set(question, id);

    // A range that is still being typed could ask for millions of choices.
    const scale =
      type.scale?.editable && !validRange(question, type.scale)
        ? type.scale
        : scaleOf(question);

    return {
      digest: id,
      question_key: id,
      show_if: when ? `${ids.get(parent)}:${when.op}:${when.value}` : null,
      question: escapeExpression(oneLine(question.text)),
      response_type: type.responseType,
      response_required: question.required,
      has_options: !!type.choices,
      is_multiple_choice: !!type.multiple,
      options: (type.choices ? question.choices : [])
        .map(oneLine)
        .filter(Boolean)
        .map((choice, index) => ({
          digest: `${id}-${index}`,
          html: escapeExpression(choice),
        })),
      min: scale?.min,
      max: scale?.max,
    };
  });

  return { name: PREVIEW_NAME, title: oneLine(draft.title), fields };
}

/**
 * A value as one trimmed line, which is all a question or a choice can hold.
 *
 * @param {string|null|undefined} text
 * @returns {string}
 */
export function oneLine(text) {
  return (text ?? "").replace(/\s*\n\s*/g, " ").trim();
}

function choiceProblems(question, path) {
  const problems = [];
  const seen = new Set();

  question.choices.forEach((choice, index) => {
    const text = oneLine(choice);

    if (text && seen.has(text)) {
      problems.push({
        path: `${path}.choices.${index}`,
        code: "duplicate_choice",
      });
    }
    seen.add(text);
  });

  seen.delete("");
  if (seen.size === 0) {
    problems.push({ path: `${path}.choices.0`, code: "too_few_choices" });
  }

  return problems;
}

function validRange(question, scale) {
  const { min, max } = scaleOf(question);

  return (
    Number.isInteger(min) &&
    Number.isInteger(max) &&
    min >= -2147483648 &&
    max <= 2147483647 &&
    min <= max &&
    max - min < scale.maxChoices
  );
}

function uniqueKey(text, taken) {
  const words =
    text
      .normalize("NFKD")
      .replace(/\p{M}+/gu, "")
      .toLowerCase()
      .match(/[a-z0-9]+/g) ?? [];
  const slug = words.join("_").slice(0, KEY_LENGTH).replace(/_+$/, "");
  // A key starts with a letter.
  const base = /^[a-z]/.test(slug)
    ? slug
    : ["q", slug].filter(Boolean).join("_");

  let key = base;
  for (let n = 2; taken.has(key); n++) {
    key = `${base}_${n}`;
  }

  return key;
}
