import PreviewNodeView from "discourse/components/composer/preview-node-view";
import { previewSourceNode } from "discourse/lib/composer/preview-block";
import SurveyComposerPreview from "../components/survey-builder/composer-preview";
import { openSurveyBuilder } from "../components/survey-builder/modal";

const WRAPPER = "div_survey_wrap";

// A no-op when the block has gone since the builder opened.
function replaceSource(view, node, markup) {
  let position;

  view.state.doc.descendants((candidate, pos) => {
    if (candidate === node) {
      position = pos;
    }

    return position === undefined;
  });

  if (position === undefined) {
    return;
  }

  // Past the block's own start and the start of the source inside it.
  const start = position + 2;

  view.dispatch(
    view.state.tr.replaceWith(
      start,
      start + node.textContent.length,
      view.state.schema.text(markup)
    )
  );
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
          action: ({ node, view, context }) =>
            openSurveyBuilder(context.modal, {
              text: node.textContent,
              onSave: (markup) => replaceSource(view, node, markup),
            }),
        },
      ],
    },
  },

  nodeViews: {
    survey: {
      component: PreviewNodeView,
      hasContent: true,
      options: { preview: SurveyComposerPreview },
    },
  },

  parse: {
    [WRAPPER](state, token, tokens, index) {
      // Cooking needs the tokens inside a survey; the editor keeps the markup
      // instead, so they are dropped before any other handler sees them.
      let depth = 1;
      let close = index;
      while (depth > 0 && ++close < tokens.length) {
        if (tokens[close].type === WRAPPER) {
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
