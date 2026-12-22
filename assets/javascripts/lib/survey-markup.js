import { buildBBCodeAttrs, parseAsync } from "discourse/lib/text";
import {
  DATA_PREFIX,
  DEFAULT_SURVEY_NAME,
  QUESTION_TYPES,
  SHOW_IF,
  SURVEY_WRAPPER_TOKEN,
} from "./discourse-markdown/survey";
import {
  emptyDraft,
  flatten,
  oneLine,
  problemsIn,
  scaleOf,
  withKeys,
} from "./survey-draft";

/**
 * @typedef {import("./survey-draft").SurveyDraft} SurveyDraft
 * @typedef {import("./survey-draft").Problem} Problem
 *
 * @typedef {Object} SurveyRead
 * @property {SurveyDraft} draft
 * @property {string} source The `[survey]…[/survey]` block as the text has it.
 * @property {boolean} unsupported Whether the builder would lose content or
 *   cannot identify a unique block to replace.
 */

const INTEGER = /^-?\d+$/;
const RULE = new RegExp(
  `^([^:]+):(${Object.keys(SHOW_IF).join("|")}):(-?\\d{1,10})$`
);

// The attributes of a question that a draft models. It keeps the rest as extras.
const MODELLED = ["question", "key", "required", "show-if", "field-id", "type"];

// The values the server stores as "not required".
const NOT_REQUIRED = new Set(["false", "FALSE", "f", "F", "0", "off", "OFF"]);

// What wraps the text of a choice.
const CHOICE_TOKENS = new Set([
  "bullet_list_open",
  "bullet_list_close",
  "ordered_list_open",
  "ordered_list_close",
  "paragraph_open",
  "paragraph_close",
]);

const ORDERED_ITEM = /^(\d{1,9})([.)])(?=\s|$)/;
const BLOCK_START =
  /^(?:#{1,6}(?:\s|$)|>|[-+*](?:\s|$)|([-*_])(?:\s*\1){2,}\s*$|```|~~~)/;

/**
 * Reads the first survey in a piece of Markdown with the rules that cook the
 * post, so a draft cannot disagree with what the server stores.
 *
 * @param {string} text
 * @returns {Promise<SurveyRead|null>} Null when the text holds no survey.
 */
export async function readSurvey(text) {
  const tokens = await parseAsync(text);
  const start = tokens.findIndex(
    (token) => token.type === SURVEY_WRAPPER_TOKEN && token.nesting === 1
  );

  if (start === -1) {
    return null;
  }

  const draft = emptyDraft();
  const sources = new Map();
  let unsupported = false;
  let open = null;
  let items = 0;
  let itemHasChoice = false;

  for (let index = start + 2; tokens[index].type !== "survey_close"; index++) {
    const token = tokens[index];
    const [, type, edge] = token.type.match(/^(.*)_(open|close)$/) ?? [];

    if (QUESTION_TYPES[type] && edge === "open") {
      const attrs = attributesOf(token);
      unsupported ||= !!open;
      open = questionFrom(type, attrs);
      if (open.key) {
        unsupported ||= draft.readKeys.includes(open.key);
        draft.readKeys.push(open.key);
      }
      unsupported ||= !place(open, attrs, draft, sources);
    } else if (QUESTION_TYPES[type]) {
      open = null;
      items = 0;
    } else if (!open || !QUESTION_TYPES[open.type].choices) {
      unsupported = true;
    } else if (CHOICE_TOKENS.has(token.type)) {
      continue;
    } else if (token.type === "list_item_open") {
      items++;
      itemHasChoice = false;
    } else if (token.type === "list_item_close") {
      items--;
    } else if (
      token.type === "inline" &&
      items === 1 &&
      !itemHasChoice &&
      !token.content.includes("\n")
    ) {
      open.choices.push(token.content);
      itemHasChoice = true;
    } else {
      unsupported = true;
    }
  }

  const { title = "", name, ...extras } = attributesOf(tokens[start + 1]);
  draft.title = title;
  draft.extras = name === DEFAULT_SURVEY_NAME ? extras : { name, ...extras };

  // The editor replaces the first literal match, which could be a fenced example.
  const { source } = tokens[start].meta;
  const offset = text.indexOf(source);
  unsupported ||= offset === -1 || offset !== text.lastIndexOf(source);

  return { draft, source, unsupported };
}

/**
 * Writes a draft as markup, then proves the markup by reading it back.
 *
 * The draft is rejected when it has problems, or when the parser does not
 * read the same survey back. The second check is what stops a value from
 * adding or breaking a question, so no list of escapes has to be complete.
 *
 * @param {SurveyDraft} draft
 * @returns {Promise<{ markup: string } | { rejected: Problem[] }>}
 */
export async function writeSurvey(draft) {
  const ready = prepared(draft);
  const problems = problemsIn(ready);

  if (problems.length > 0) {
    return { rejected: problems };
  }

  const markup = render(ready);
  const back = await readSurvey(markup);
  const path =
    back?.source === markup
      ? firstDifference(facts(ready), facts(back.draft))
      : "title";

  if (path || back?.unsupported) {
    return { rejected: [{ path: path ?? "title", code: "not_plain_text" }] };
  }

  return { markup };
}

function attributesOf(token) {
  return Object.fromEntries(
    token.attrs
      .filter(([name]) => name.startsWith(DATA_PREFIX))
      .map(([name, value]) => [name.slice(DATA_PREFIX.length), value])
  );
}

function questionFrom(type, attributes) {
  const { question: text = "", key = null, required, min, max } = attributes;
  const editable = QUESTION_TYPES[type].scale?.editable;
  const modelled = editable ? [...MODELLED, "min", "max"] : MODELLED;

  return {
    type,
    text,
    required: !NOT_REQUIRED.has(required),
    choices: [],
    min: editable && INTEGER.test(min) ? Number(min) : null,
    max: editable && INTEGER.test(max) ? Number(max) : null,
    key,
    origin: { key, text, digest: attributes["field-id"] ?? null },
    followUps: [],
    extras: Object.fromEntries(
      Object.entries(attributes).filter(([name]) => !modelled.includes(name))
    ),
  };
}

// Puts a question under its source, or at the top level. Returns whether its
// attributes were all understood.
function place(question, attributes, draft, sources) {
  const [, key, op, threshold] = RULE.exec(attributes["show-if"]) ?? [];
  const source = sources.get(key);
  const scale = source && scaleOf(source);
  const value = Number(threshold);
  const usable = scale && value >= scale.min && value <= scale.max;

  if (usable) {
    source.followUps.push({ when: { op, value }, question });
  } else {
    draft.questions.push(question);
  }

  if (question.key && scaleOf(question)) {
    sources.set(question.key, question);
  }

  const readRange =
    !QUESTION_TYPES[question.type].scale?.editable ||
    [attributes.min, attributes.max].every(
      (bound) => bound === undefined || INTEGER.test(bound)
    );

  return (usable || !attributes["show-if"]) && readRange;
}

// The draft as it will be stored. A value that was read from markup is not
// changed, so untouched questions and choices keep their identity.
function prepared(draft) {
  const clean = (question) => ({
    ...question,
    text:
      question.origin?.text === question.text
        ? question.text
        : inlineOnly(question.text),
    choices: question.choices.map(inlineOnly),
    followUps: question.followUps.map(({ when, question: child }) => ({
      when,
      question: clean(child),
    })),
  });

  return withKeys({
    ...draft,
    title: oneLine(draft.title),
    questions: draft.questions.map(clean),
  });
}

// One line that Markdown reads as text. A leading block marker would turn a
// choice into a heading or a list, and a question into no text at all.
function inlineOnly(text) {
  const line = oneLine(text);

  if (ORDERED_ITEM.test(line)) {
    return line.replace(ORDERED_ITEM, "$1\\$2");
  }

  return BLOCK_START.test(line) ? `\\${line}` : line;
}

function render(draft) {
  const { name, ...extras } = draft.extras;
  const lines = [tag("survey", { name, title: draft.title, ...extras })];

  flatten(draft).forEach(({ question, parent, when }) => {
    const type = QUESTION_TYPES[question.type];

    lines.push(
      tag(question.type, {
        question: question.text,
        key: question.key,
        "show-if": when && `${parent.key}:${when.op}:${when.value}`,
        required: question.required ? null : "false",
        min: type.scale?.editable ? question.min : null,
        max: type.scale?.editable ? question.max : null,
        ...question.extras,
      })
    );

    if (type.choices) {
      question.choices
        .filter(Boolean)
        .forEach((choice) => lines.push(`- ${choice}`));
    }

    lines.push(`[/${question.type}]`);
  });

  lines.push("[/survey]");

  return lines.join("\n");
}

function tag(name, attributes) {
  // The attribute builder drops falsy values, and 0 is a valid minimum.
  const strings = Object.fromEntries(
    Object.entries(attributes)
      .filter(
        ([, value]) => value !== null && value !== undefined && value !== ""
      )
      .map(([key, value]) => [key, String(value)])
  );
  const built = buildBBCodeAttrs(strings);

  return built ? `[${name} ${built}]` : `[${name}]`;
}

function stableExtras(extras) {
  return JSON.stringify(
    Object.entries(extras).sort(([a], [b]) => a.localeCompare(b))
  );
}

// What a draft stores, as a flat list of [form path, value]. Two drafts hold
// the same survey when their lists hold the same values in the same order.
function facts(draft) {
  const list = [
    ["title", draft.title],
    ["title", stableExtras(draft.extras)],
  ];

  flatten(draft).forEach(({ question, path, when, rulePath }) => {
    const type = QUESTION_TYPES[question.type];

    if (when) {
      list.push([`${rulePath}.value`, `${when.op}:${when.value}`]);
    }

    list.push(
      [`${path}.type`, `${path}:${question.type}`],
      [`${path}.text`, question.text],
      [`${path}.text`, `${question.key}:${stableExtras(question.extras)}`],
      [`${path}.required`, question.required]
    );

    if (type.scale?.editable) {
      list.push([`${path}.min`, `${question.min}:${question.max}`]);
    }

    if (type.choices) {
      question.choices.forEach((choice, index) => {
        if (choice) {
          list.push([`${path}.choices.${index}`, choice]);
        }
      });
    }
  });

  return list;
}

function firstDifference(expected, actual) {
  const index = expected.findIndex(
    ([, value], position) => actual[position]?.[1] !== value
  );

  if (index !== -1) {
    return expected[index][0];
  }

  return actual.length > expected.length ? expected.at(-1)[0] : null;
}
