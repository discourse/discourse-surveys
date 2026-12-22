# frozen_string_literal: true

RSpec.describe DiscourseSurveys::AdminSurveysController do
  fab!(:admin)
  fab!(:user)

  before { SiteSetting.surveys_enabled = true }

  let(:create_survey) do
    lambda do |post_record, raw|
      surveys = DiscourseSurveys::Helper.extract(raw, post_record.topic_id, post_record.user_id)
      surveys.each { |survey| DiscourseSurveys::Helper.create!(post_record.id, survey) }
      Survey.find_by(post_id: post_record.id)
    end
  end

  describe "#index" do
    context "when not logged in" do
      it "returns 404" do
        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(404)
      end
    end

    context "when logged in as a regular user" do
      before { sign_in(user) }

      it "returns 404" do
        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(404)
      end
    end

    context "when logged in as admin" do
      before { sign_in(admin) }

      it "returns an empty list when no surveys exist" do
        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(200)
        expect(response.parsed_body["surveys"]).to eq([])
      end

      it "returns surveys with metadata" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="feedback"]
          [radio question="Rating:"]
          - Good
          - Bad
          [/radio]
          [/survey]
        MD

        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(200)

        surveys = response.parsed_body["surveys"]
        expect(surveys.length).to eq(1)
        expect(surveys[0]["name"]).to eq("feedback")
        expect(surveys[0]["field_count"]).to eq(1)
        expect(surveys[0]["response_count"]).to eq(0)
        expect(surveys[0]["topic_id"]).to eq(post_record.topic_id)
      end

      it "returns correct response counts" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="test"]
          [radio question="Pick one:"]
          - Alpha
          - Beta
          [/radio]
          [/survey]
        MD

        field = survey.survey_fields.first
        option = field.survey_field_options.first
        DiscourseSurveys::Helper.submit_response(
          post_record.id,
          survey.name,
          { field.digest => option.digest },
          user,
        )

        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.parsed_body["surveys"][0]["response_count"]).to eq(1)
      end

      it "paginates results and includes load_more_surveys URL" do
        (DiscourseSurveys::AdminSurveysController::PAGE_SIZE + 1).times do |i|
          post_record = Fabricate(:post, user: admin)

          create_survey.call(post_record, <<~MD)
            [survey name="s#{i}"]
            [radio question="Q:"]
            - A
            [/radio]
            [/survey]
          MD
        end

        get "/admin/plugins/discourse-surveys/surveys.json"
        body = response.parsed_body
        expect(body["surveys"].length).to eq(DiscourseSurveys::AdminSurveysController::PAGE_SIZE)
        expect(body["total_rows_surveys"]).to eq(
          DiscourseSurveys::AdminSurveysController::PAGE_SIZE + 1,
        )
        expect(body["load_more_surveys"]).to include("page=1")

        get "/admin/plugins/discourse-surveys/surveys.json?page=1"
        body = response.parsed_body
        expect(body["surveys"].length).to eq(1)
        expect(body["load_more_surveys"]).to be_nil
      end

      it "excludes surveys on deleted posts" do
        post_record = Fabricate(:post, user: admin)
        create_survey.call(post_record, <<~MD)
          [survey name="deleted"]
          [radio question="Q:"]
          - A
          [/radio]
          [/survey]
        MD

        post_record.trash!

        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.parsed_body["surveys"]).to eq([])
      end
    end
  end

  describe "#responses" do
    fab!(:post_record) { Fabricate(:post, user: admin) }

    let(:survey) { create_survey.call(post_record, <<~MD) }
        [survey name="full" title="Team survey"]
        [checkbox question="Favorite colors:"]
        - Red
        - Blue
        - Green
        [/checkbox]
        [textarea question="Comments:" required="false"]
        [/textarea]
        [/survey]
      MD
    let(:color_field) { survey.survey_fields.first }
    let(:comment_field) { survey.survey_fields.second }

    def respond(user, colors:, comment:)
      digests =
        color_field.survey_field_options.select { |o| colors.include?(o.html) }.map(&:digest)
      DiscourseSurveys::Helper.submit_response(
        post_record.id,
        survey.name,
        { color_field.digest => digests, comment_field.digest => comment },
        user,
      )
    end

    def option_ids(*labels)
      color_field.survey_field_options.select { |o| labels.include?(o.html) }.map(&:id)
    end

    def get_responses(**params)
      params[:filters] = params[:filters].to_json if params[:filters].is_a?(Hash)
      get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses.json", params: params
    end

    def usernames
      response.parsed_body["responses"].map { |r| r["user"]["username"] }
    end

    it "is not available to regular users" do
      sign_in(user)
      get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses.json"
      expect(response.status).to eq(404)
    end

    it "is not available to moderators" do
      sign_in(Fabricate(:moderator))
      get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses.json"
      expect(response.status).to eq(403)
    end

    context "when logged in as admin" do
      before { sign_in(admin) }

      it "returns 404 for an unknown survey" do
        get "/admin/plugins/discourse-surveys/surveys/-1/responses.json"
        expect(response.status).to eq(404)
      end

      it "groups answers by respondent, newest first, without exposing emails" do
        other_user = Fabricate(:user)
        freeze_time(2.days.ago) { respond(user, colors: %w[Red Green], comment: "Great!") }
        respond(other_user, colors: %w[Blue], comment: "")

        get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses.json"

        expect(response.status).to eq(200)
        body = response.parsed_body
        expect(body["survey"]).to include("title" => "Team survey", "response_count" => 2)
        expect(body["load_more_responses"]).to be_nil
        expect(body["responses"].map { |r| r["user"]["username"] }).to eq(
          [other_user.username, user.username],
        )
        expect(body["fields"].map { |field| field["type"] }).to eq(%w[checkbox textarea])
        expect(body["responses"].last["answers"]).to eq(
          color_field.id.to_s => option_ids("Red", "Green"),
          comment_field.id.to_s => "Great!",
        )
        expect(response.body).not_to include(user.email)
      end

      it "lists chosen options in survey order" do
        option_ids("Red", "Green").reverse_each do |id|
          SurveyResponse.create!(user:, survey_field: color_field, survey_field_option_id: id)
        end

        get_responses
        expect(response.parsed_body["responses"].first["answers"]).to eq(
          color_field.id.to_s => option_ids("Red", "Green"),
        )
      end

      context "with filters" do
        fab!(:alice) { Fabricate(:user, username: "alice") }
        fab!(:bob) { Fabricate(:user, username: "bob") }

        before do
          freeze_time(2.days.ago) { respond(alice, colors: %w[Red Green], comment: "100% great") }
          respond(bob, colors: %w[Blue], comment: "")
        end

        it "filters by respondent" do
          get_responses(respondent: "ALI")
          expect(usernames).to eq(%w[alice])
          expect(response.parsed_body["matching_count"]).to eq(1)
          expect(response.parsed_body["survey"]["response_count"]).to eq(2)
        end

        it "filters by any of the chosen options and still returns every answer" do
          get_responses(filters: { color_field.id => { values: [option_ids("Red").first.to_s] } })
          expect(usernames).to eq(%w[alice])
          expect(response.parsed_body["responses"].first["answers"]).to eq(
            color_field.id.to_s => option_ids("Red", "Green"),
            comment_field.id.to_s => "100% great",
          )

          get_responses(
            filters: {
              color_field.id => {
                values: option_ids("Red", "Blue").map(&:to_s),
              },
            },
          )
          expect(usernames).to eq(%w[bob alice])
        end

        it "filters by text without treating it as a pattern" do
          get_responses(filters: { comment_field.id => { contains: "0% G" } })
          expect(usernames).to eq(%w[alice])

          get_responses(filters: { comment_field.id => { contains: "1%great" } })
          expect(usernames).to eq([])
        end

        it "treats missing and blank answers as unanswered" do
          SurveyResponse.create!(
            user:,
            survey_field: color_field,
            survey_field_option_id: option_ids("Red").first,
          )

          get_responses(filters: { comment_field.id => { answered: false } })
          expect(usernames).to contain_exactly("bob", user.username)

          get_responses(filters: { comment_field.id => { answered: true } })
          expect(usernames).to eq(%w[alice])
        end

        it "combines filters" do
          red = { values: [option_ids("Red").first.to_s] }
          get_responses(respondent: "bob", filters: { color_field.id => red })
          expect(usernames).to eq([])
          expect(response.parsed_body["matching_count"]).to eq(0)
        end

        it "keeps the filters when loading more" do
          stub_const(DiscourseSurveys::AdminSurveysController, "PAGE_SIZE", 1) do
            respond(user, colors: %w[Blue], comment: "Hello")
            get_responses(filters: { comment_field.id => { answered: true } })
            expect(usernames).to eq([user.username])

            get response.parsed_body["load_more_responses"], as: :json
            expect(usernames).to eq(%w[alice])
            expect(response.parsed_body["load_more_responses"]).to be_nil
          end
        end

        it "rejects invalid filters" do
          other_survey = create_survey.call(Fabricate(:post, user: admin), <<~MD)
            [survey name="other"]
            [textarea question="Q:"]
            [/textarea]
            [/survey]
          MD

          [
            "nope",
            "[]",
            { other_survey.survey_fields.first.id => { answered: true } },
            { color_field.id => { values: ["0"] } },
            { color_field.id => { values: "0" } },
            { comment_field.id => { min: 1, max: 2 } },
            { comment_field.id => {} },
          ].each do |filters|
            get_responses(filters: filters)
            expect(response.status).to eq(400), "expected 400 for #{filters}"
          end

          get_responses(respondent: %w[a b])
          expect(response.status).to eq(400)
        end

        it "exports only the matching responses" do
          get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/export-csv",
              params: {
                respondent: "alice",
              }
          rows = CSV.parse(response.body)
          expect(rows.drop(1)).to eq([[alice.username, alice.email, "Red, Green", "100% great"]])
        end
      end

      it "filters by star, thumbs and number answers" do
        rated = create_survey.call(Fabricate(:post, user: admin), <<~MD)
          [survey name="rated"]
          [star question="Stars:"]
          [/star]
          [thumbs question="Thumbs:"]
          [/thumbs]
          [number question="Hours:" min="1" max="100"]
          [/number]
          [/survey]
        MD
        star, thumbs, number = rated.survey_fields.to_a
        low, high = Fabricate.times(2, :user)
        { low => %w[2 -1 9], high => %w[5 +1 50] }.each do |respondent, values|
          [star, thumbs, number].zip(values) do |survey_field, value|
            SurveyResponse.create!(user: respondent, survey_field:, value:)
          end
        end

        {
          { star.id => { values: %w[4 5] } } => [high],
          { thumbs.id => { values: %w[-1] } } => [low],
          { number.id => { min: 10, max: nil } } => [high],
          { number.id => { min: 1, max: 9 } } => [low],
        }.each do |filters, expected|
          get "/admin/plugins/discourse-surveys/surveys/#{rated.id}/responses.json",
              params: {
                filters: filters.to_json,
              }
          expect(usernames).to eq(expected.map(&:username))
        end
      end

      it "paginates by respondent" do
        stub_const(DiscourseSurveys::AdminSurveysController, "PAGE_SIZE", 1) do
          other_user = Fabricate(:user)
          freeze_time(2.days.ago) { respond(user, colors: %w[Red Green], comment: "First") }
          respond(other_user, colors: %w[Red Blue], comment: "Second")

          get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses.json"
          expect(response.parsed_body["responses"].map { |r| r["user"]["username"] }).to eq(
            [other_user.username],
          )

          get response.parsed_body["load_more_responses"], as: :json
          expect(response.parsed_body["responses"].map { |r| r["user"]["username"] }).to eq(
            [user.username],
          )
          expect(response.parsed_body["load_more_responses"]).to be_nil
        end
      end
    end
  end

  describe "#export_csv" do
    context "when not logged in" do
      it "returns 404" do
        get "/admin/plugins/discourse-surveys/surveys/999/export-csv"
        expect(response.status).to eq(404)
      end
    end

    context "when logged in as admin" do
      before { sign_in(admin) }

      it "returns 404 for non-existent survey" do
        get "/admin/plugins/discourse-surveys/surveys/999/export-csv"
        expect(response.status).to eq(404)
      end

      it "exports CSV with no-responses message for a survey without responses" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="empty"]
          [radio question="Q:"]
          - A
          [/radio]
          [/survey]
        MD

        get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/export-csv"
        expect(response.status).to eq(200)
        expect(response.headers["Content-Type"]).to include("text/csv")
        expect(response.headers["Content-Disposition"]).to include("attachment")

        csv = CSV.parse(response.body)
        expect(csv[0]).to eq([I18n.t("survey.csv.no_responses")])
      end

      it "exports CSV with user responses" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="full"]
          [radio question="Favorite color:"]
          - Red
          - Blue
          [/radio]
          [textarea question="Comments:"]
          [/textarea]
          [/survey]
        MD

        radio_field = survey.survey_fields.find { |f| f.question.include?("Favorite color") }
        text_field = survey.survey_fields.find { |f| f.question.include?("Comments") }
        red_option = radio_field.survey_field_options.find { |o| o.html.include?("Red") }

        DiscourseSurveys::Helper.submit_response(
          post_record.id,
          survey.name,
          { radio_field.digest => red_option.digest, text_field.digest => "Great survey!" },
          user,
        )

        get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/export-csv"
        expect(response.status).to eq(200)

        csv = CSV.parse(response.body)
        expect(csv[0]).to include(I18n.t("survey.csv.username"), I18n.t("survey.csv.email"))
        expect(csv[1]).to include(user.username, user.email)
        expect(csv[1]).to include("Red")
        expect(csv[1]).to include("Great survey!")
      end
    end
  end
end
