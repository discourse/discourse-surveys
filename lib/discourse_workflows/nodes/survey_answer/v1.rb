# frozen_string_literal: true

if defined?(DiscourseWorkflows)
  module DiscourseWorkflows
    module Nodes
      module SurveyAnswer
        class V1 < NodeType
          description(
            name: "condition:survey_answer",
            version: "1.0",
            defaults: {
              icon: "arrows-split-up-and-left",
              color: "blue",
            },
            available: -> { SiteSetting.surveys_enabled },
            unavailable_reason_key: "discourse_workflows.node_unavailable.requires_surveys",
            outputs: [
              { key: "true", label_key: "discourse_workflows.branch.true" },
              { key: "false", label_key: "discourse_workflows.branch.false" },
            ],
            capabilities: {
              run_scope: "per_item",
            },
            output_contracts: [{ mode: :passthrough }, { mode: :passthrough }],
            properties: {
              question_key: {
                type: :string,
                required: true,
              },
              threshold: {
                type: :integer,
                required: true,
                default: 2,
              },
            },
          )

          def execute(exec_ctx)
            exec_ctx
              .input_items
              .each_with_index
              .partition do |item, index|
                key = exec_ctx.get_node_parameter(:question_key, index)
                threshold = Integer(exec_ctx.get_node_parameter(:threshold, index, default: 2))
                answers = item["json"]["answers"]
                answers.is_a?(Array) &&
                  answers.any? do |answer|
                    answer.is_a?(Hash) && answer["key"] == key && answer["value"].is_a?(Integer) &&
                      answer["value"] <= threshold
                  end
              end
              .map { |items| items.map(&:first) }
          end
        end
      end
    end
  end
end
