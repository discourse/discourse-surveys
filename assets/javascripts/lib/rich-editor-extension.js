import { schedule } from "@ember/runloop";
import PreviewNodeView from "discourse/components/composer/preview-node-view";
import { previewSourceNode } from "discourse/lib/composer/preview-block";
import { i18n } from "discourse-i18n";
import SurveyComposerPreview from "../components/survey-builder/composer-preview";
import InlineSurveyBuilder from "../components/survey-builder/inline";
import { SURVEY_WRAPPER_TOKEN } from "./discourse-markdown/survey";
import { emptyDraft } from "./survey-draft";
import { readSurvey } from "./survey-markup";

const BUILDER = "discourse-surveys:builder";

let activeEditor = null;
let openOnMount = false;

export function openInlineSurveyBuilder() {
  if (activeEditor && !activeEditor.view.isDestroyed) {
    openOnMount = false;
    editSurvey(activeEditor.view, activeEditor.context);
    return true;
  }
  openOnMount = true;
  return false;
}

export function cancelPendingSurveyBuilder() {
  openOnMount = false;
}

async function editSurvey(view, context, target) {
  const { doc } = view.state;
  let survey;
  doc.descendants((node, pos) => {
    if (
      !survey &&
      node.type.name === "survey" &&
      (!target || node === target)
    ) {
      survey = { node, pos };
    }
    return !survey;
  });

  const read = survey && (await readSurvey(survey.node.textContent));
  if (view.isDestroyed || view.state.doc !== doc || (target && !survey)) {
    return;
  }
  if (survey && (!read || read.unsupported)) {
    context.dialog.alert(i18n("discourse_surveys.builder.unsupported"));
    return;
  }

  // The preview toolbar stays open while one of its buttons has focus.
  if (target) {
    view.focus();
  }
  view.dispatch(
    view.state.tr.setMeta(BUILDER, {
      pos: survey?.pos,
      draft: read?.draft ?? emptyDraft(),
    })
  );
}

function builderPlugin({ pmState, pmView, pmHistory, getContext }) {
  const { Decoration, DecorationSet } = pmView;
  const cleanups = new WeakMap();

  function widget(view, model) {
    const context = getContext();
    const dom = document.createElement("div");

    function finish(markup) {
      if (view.isDestroyed) {
        return;
      }
      const { state } = view;
      const active = plugin.getState(state);
      if (active?.model !== model) {
        return;
      }

      const tr = state.tr.setMeta(BUILDER, null);
      if (markup) {
        const node = state.schema.nodes.survey.create(
          null,
          previewSourceNode(state.schema, markup)
        );
        pmHistory.closeHistory(tr);
        const { selection } = active;
        const emptyTopParagraph =
          selection.empty &&
          selection.$from.depth === 1 &&
          selection.$from.parent.type.name === "paragraph" &&
          selection.$from.parent.content.size === 0;
        if (model.isNew && !emptyTopParagraph) {
          // Keep quotes, lists, headings, code blocks, and typed paragraphs intact.
          const pos = blockBoundary(selection);
          tr.insert(pos, node);
          tr.setSelection(pmState.NodeSelection.create(tr.doc, pos));
        } else {
          const target = model.isNew
            ? pmState.Selection.near(selection.$from)
            : selection;
          tr.setSelection(target).replaceSelectionWith(node);
        }
      } else if (markup === "") {
        pmHistory.closeHistory(tr);
        tr.setSelection(active.selection).deleteSelection();
      } else {
        tr.setSelection(active.originalSelection);
      }
      view.dispatch(tr.scrollIntoView());
      view.focus();
    }

    const component = {
      dom,
      component: InlineSurveyBuilder,
      options: { model: { ...model, onSave: finish }, cancel: () => finish() },
    };
    context.addGlimmerNodeView(component);
    return { dom, destroy: () => context.removeGlimmerNodeView(component) };
  }

  function blockBoundary({ $from }) {
    return $from.depth ? $from.after(1) : $from.pos;
  }

  function open(tr, { pos, draft }) {
    const isNew = pos === undefined;
    const model = { draft, isNew };
    const selection = isNew
      ? tr.selection
      : pmState.NodeSelection.create(tr.doc, pos);
    const anchor = isNew ? blockBoundary(selection) : pos;
    const decorations = [
      Decoration.widget(
        anchor,
        (view) => {
          const { dom, destroy } = widget(view, model);
          cleanups.set(dom, destroy);
          return dom;
        },
        {
          stopEvent(event) {
            if (event.type === "keydown" || event.type === "keyup") {
              event.stopPropagation();
            }
            return true;
          },
          ignoreSelection: true,
          destroy: (dom) => {
            cleanups.get(dom)?.();
            cleanups.delete(dom);
          },
        }
      ),
    ];
    if (!isNew) {
      decorations.push(
        Decoration.node(pos, selection.to, { style: "display: none" })
      );
    }
    return {
      model,
      selection,
      originalSelection: tr.selection,
      decorations: DecorationSet.create(tr.doc, decorations),
    };
  }

  // A decoration keeps unfinished questions out of Markdown, autosaves and undo.
  const plugin = new pmState.Plugin({
    state: {
      init: () => null,
      apply(tr, active) {
        const request = tr.getMeta(BUILDER);
        if (request === null) {
          return null;
        }
        if (active) {
          if (!tr.docChanged) {
            return active;
          }
          const selection = active.selection.map(tr.doc, tr.mapping);
          if (!active.model.isNew && selection.node !== active.selection.node) {
            return null;
          }
          const decorations = active.decorations.map(tr.mapping, tr.doc);
          return decorations === DecorationSet.empty
            ? null
            : {
                ...active,
                selection,
                originalSelection: active.originalSelection.map(
                  tr.doc,
                  tr.mapping
                ),
                decorations,
              };
        }
        if (!request) {
          return null;
        }
        return open(tr, request);
      },
    },
    appendTransaction(_transactions, previous, state) {
      const active = plugin.getState(state);
      if (!active || active.model.isNew || plugin.getState(previous)) {
        return;
      }

      // A selected preview owns the composer toolbar, even when hidden.
      const { $from, $to } = active.selection;
      const cursor =
        pmState.Selection.findFrom($to, 1, true) ||
        pmState.Selection.findFrom($from, -1, true) ||
        pmState.Selection.fromJSON(state.doc, {
          type: "gapcursor",
          pos: $to.pos,
        });
      return state.tr.setSelection(cursor);
    },
    view(editorView) {
      const entry = { view: editorView, context: getContext() };
      activeEditor = entry;
      if (openOnMount) {
        openOnMount = false;
        schedule("afterRender", () => {
          if (!editorView.isDestroyed) {
            editSurvey(editorView, entry.context);
          }
        });
      }
      return {
        destroy() {
          if (activeEditor === entry) {
            activeEditor = null;
          }
        },
      };
    },
    props: {
      editable: (state) => !plugin.getState(state),
      decorations: (state) => plugin.getState(state)?.decorations,
    },
  });
  return plugin;
}

/**
 * A survey is one block that holds its markup verbatim, so the editor never
 * rewrites a survey: only a save from the builder changes it.
 *
 * @type {import("discourse/lib/composer/rich-editor-extensions").RichEditorExtension}
 */
const extension = {
  nodeSpec: {
    survey: {
      group: "block",
      content: "preview_source",
      atom: true,
      defining: true,
      isolating: true,
      createGapCursor: true,
      parseDOM: [
        {
          tag: "div.survey-source",
          getContent: (dom, schema) =>
            schema.nodes.survey.create(
              null,
              previewSourceNode(schema, dom.textContent)
            ).content,
        },
      ],
      toDOM: () => ["div", { class: "survey-source" }, 0],
      previewControls: [
        {
          id: "survey-edit",
          icon: "pencil",
          label: "discourse_surveys.builder.edit",
          title: "discourse_surveys.builder.edit",
          className: "composer-preview-toolbar__survey-edit",
          action: ({ node, view, context }) => editSurvey(view, context, node),
        },
      ],
    },
  },

  plugins: builderPlugin,

  commands: ({ getContext }) => ({
    editSurvey: () => (_state, _dispatch, view) => {
      editSurvey(view, getContext());
      return true;
    },
  }),

  nodeViews: {
    survey: {
      component: PreviewNodeView,
      hasContent: true,
      options: { preview: SurveyComposerPreview },
    },
  },

  parse: {
    [SURVEY_WRAPPER_TOKEN](state, token, tokens, index) {
      // Cooking needs the tokens inside a survey; the editor keeps the markup
      // instead, so they are dropped before any other handler sees them.
      let depth = 1;
      let close = index;
      while (depth > 0 && ++close < tokens.length) {
        if (tokens[close].type === SURVEY_WRAPPER_TOKEN) {
          depth += tokens[close].nesting;
        }
      }
      tokens.splice(index + 1, close - index);

      state.openNode(state.schema.nodes.survey);
      state.openNode(state.schema.nodes.preview_source);
      state.addText(token.meta.source);
      state.closeNode();
      state.closeNode();
    },
  },

  serializeNode: {
    survey(state, node) {
      state.text(node.textContent, false);
      state.closeBlock(node);
    },
  },
};

export default extension;
