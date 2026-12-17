# frozen_string_literal: true

if defined?(DiscourseWorkflows)
  RSpec.describe DiscourseWorkflows::Nodes::SurveyAnswer::V1, discourse_workflows: true do
    before { SiteSetting.surveys_enabled = true }

    describe "#execute" do
      it "routes answers at or below the threshold and skips missing keys" do
        items = [
          { "json" => { "answers" => [{ "key" => "setup", "value" => 2 }] } },
          { "json" => { "answers" => [{ "key" => "setup", "value" => 3 }] } },
          { "json" => { "answers" => [{ "key" => "other", "value" => 1 }] } },
          { "json" => {} },
          { "json" => { "answers" => [{ "key" => "setup", "value" => 0 }] } },
        ]

        result =
          execute_node_output(
            configuration: {
              "question_key" => "setup",
              "threshold" => "2",
            },
            input_items: items,
          )

        expect(result).to eq([[items.first, items.last], items[1..3]])
      end
    end
  end
end
