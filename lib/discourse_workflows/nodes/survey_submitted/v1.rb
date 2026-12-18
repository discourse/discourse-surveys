# frozen_string_literal: true

if defined?(DiscourseWorkflows)
  module DiscourseWorkflows
    module Nodes
      module SurveySubmitted
        class V1 < NodeType
          OUTPUT_SCHEMA =
            Schema.merge(
              Schema::USER_SCHEMA,
              Schema::ACTOR_SCHEMA,
              Schema.document(
                "survey_id" => {
                  "type" => "integer",
                },
                "post_id" => {
                  "type" => "integer",
                },
                "topic_id" => {
                  "type" => "integer",
                },
                "answers" => {
                  "type" => "array",
                  "items" => {
                    "type" => "object",
                    "properties" => {
                      "key" => {
                        "type" => "string",
                      },
                      "value" => {
                        "type" => "integer",
                      },
                    },
                  },
                },
              ),
            ).freeze

          description(
            name: "trigger:survey_submitted",
            version: "1.0",
            defaults: {
              icon: "square-check",
              color: "green",
            },
            group: "discourse_triggers",
            event: :survey_submitted,
            available: -> { SiteSetting.surveys_enabled },
            unavailable_reason_key: "discourse_workflows.node_unavailable.requires_surveys",
            output_contracts: [{ schema: OUTPUT_SCHEMA }],
            properties: TOPIC_SCOPE_FILTER_PROPERTIES,
          )

          def initialize(survey, payload = {})
            super(parameters: {})
            @survey = survey
            @actor = payload[:acting_user]
          end

          def valid?
            @actor.present? && @survey.visibility == ::Survey.visibility[:everyone] &&
              @survey.post&.topic.present? && @actor.guardian.can_see_post?(@survey.post)
          end

          def matches?(trigger_ctx)
            matches_topic_filters?(@survey.post.topic, trigger_ctx)
          end

          def output
            respondent = serialize_user(@actor)
            {
              survey_id: @survey.id,
              post_id: @survey.post_id,
              topic_id: @survey.post.topic_id,
              user: respondent,
              actor: respondent,
              answers: numeric_answers,
            }
          end

          private

          def numeric_answers
            @survey
              .survey_responses
              .where(user_id: @actor.id)
              .where(
                survey_fields: {
                  response_type: [
                    ::SurveyField.response_type[:star],
                    ::SurveyField.response_type[:number],
                  ],
                },
              )
              .pluck("survey_fields.question_key", "survey_fields.response_type", :value)
              .filter_map do |key, type, value|
                number = Integer(value, 10, exception: false)
                next if key.blank? || number.nil?
                next if type == ::SurveyField.response_type[:star] && !number.between?(1, 5)

                { key: key, value: number }
              end
          end
        end
      end
    end
  end
end
