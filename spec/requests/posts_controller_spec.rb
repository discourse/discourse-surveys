# frozen_string_literal: true

RSpec.describe PostsController do
  fab!(:author, :admin)
  fab!(:respondent, :user)

  before { enable_current_plugin }

  describe "#show" do
    it "tells only post editors when the survey has received a response" do
      survey_post = Fabricate(:post, user: author, raw: <<~MD)
        [survey]
        [star key="setup" question="How easy was setup?"]
        [/star]
        [/survey]
      MD

      sign_in(author)
      get "/posts/#{survey_post.id}.json"
      expect(response.parsed_body.fetch("surveys").first).to include("has_responses" => false)

      field = survey_post.surveys.first.survey_fields.first
      DiscourseSurveys::Helper.submit_response(
        survey_post.id,
        "survey",
        { field.digest => "2" },
        respondent,
      )

      get "/posts/#{survey_post.id}.json"
      expect(response.parsed_body.fetch("surveys").first).to include(
        "has_responses" => true,
        "user_responded" => false,
      )

      sign_in(respondent)
      get "/posts/#{survey_post.id}.json"
      expect(response.parsed_body.fetch("surveys").first).not_to have_key("has_responses")
    end
  end
end
