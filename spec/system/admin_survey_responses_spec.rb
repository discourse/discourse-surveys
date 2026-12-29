# frozen_string_literal: true

RSpec.describe "Admin survey responses" do
  fab!(:admin)
  fab!(:respondent) { Fabricate(:user, refresh_auto_groups: true) }

  let(:post) { Fabricate(:post, user: admin, raw: <<~MD) }
      [survey name="feedback" title="What's working?"]
      [checkbox question="Preferred **colours**:"]
      - red
      - blue
      - green
      [/checkbox]
      [star question="Overall experience?"]
      [/star]
      [thumbs question="Were you satisfied?"]
      [/thumbs]
      [textarea question="Anything else?" required="false"]
      [/textarea]
      [/survey]
    MD
  let(:survey) { Survey.find_by(post_id: post.id) }

  before do
    enable_current_plugin

    colours, star, thumbs = survey.survey_fields.to_a
    DiscourseSurveys::Helper.submit_response(
      post.id,
      survey.name,
      {
        colours.digest => colours.survey_field_options.first(2).map(&:digest),
        star.digest => "4",
        thumbs.digest => "+1",
      },
      respondent,
    )

    sign_in(admin)
  end

  it "lets an admin read responses from the survey list" do
    visit "/admin/plugins/discourse-surveys/export"
    expect(page).to have_css(".surveys-admin-table .--overview", text: "What's working?")
    expect(page).to have_css(".surveys-admin-table .--controls", text: "Export CSV")

    find(".surveys-admin-table .--overview a", text: "What's working?").click

    expect(page).to have_current_path("/admin/plugins/discourse-surveys/export/#{survey.id}")
    expect(page).to have_css(".d-page-subheader__title", text: "What's working?")
    expect(page).to have_css(".d-page-subheader__description", text: "1 response")
    expect(page).to have_css(".d-page-subheader__actions", text: "View topic")
    expect(page).to have_css(".d-page-subheader__actions", text: "Export CSV")

    within(".survey-responses-table") do
      expect(page).to have_css("th strong", text: "colours")
      expect(page).to have_link(respondent.username, href: "/u/#{respondent.username}")
      expect(all(".survey-answer__options li").map(&:text)).to eq(%w[red blue])
      expect(page).to have_content("4 out of 5")
      expect(page).to have_content("Thumbs up")
      expect(page).to have_css(".survey-answer__none", text: "No answer")
    end
  end
end
