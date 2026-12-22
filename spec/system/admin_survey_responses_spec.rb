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

    PageObjects::Components::DMenu.new(find(".survey-menu-trigger"), "survey-menu").expand
    find(".surveys-admin-view-responses").click

    expect(page).to have_current_path("/admin/plugins/discourse-surveys/export/#{survey.id}")
    expect(page).to have_css(".d-page-subheader__title", text: "What's working?")
    expect(page).to have_css(".survey-responses-table__question strong", text: "colours")

    find(".survey-responses-table__open", text: respondent.username).click

    within(".survey-response-modal") do
      expect(all(".survey-answer__options li").map(&:text)).to eq(%w[red blue])
      expect(page).to have_content("4 out of 5")
      expect(page).to have_content("Thumbs up")
      expect(page).to have_css(".survey-answer__none")
    end
  end

  it "filters responses by respondent and by answer" do
    other = Fabricate(:user, refresh_auto_groups: true)
    colours, star, thumbs = survey.survey_fields.to_a
    DiscourseSurveys::Helper.submit_response(
      post.id,
      survey.name,
      {
        colours.digest => [colours.survey_field_options.last.digest],
        star.digest => "2",
        thumbs.digest => "-1",
      },
      other,
    )

    visit "/admin/plugins/discourse-surveys/export/#{survey.id}"
    expect(page).to have_css(".survey-responses-table__open", count: 2)

    filters = PageObjects::Components::DFilterControls.new(".d-filter-controls")
    filters.toggle_dropdown_filters
    filters.select_dropdown_option("2 out of 5", dropdown_id: "question_#{star.id}")

    expect(page).to have_css(".survey-responses-table__open", count: 1, text: other.username)
    expect(page).to have_css(".survey-responses-count", text: "1 of 2 responses")

    page.refresh
    expect(page).to have_css(".survey-responses-table__open", count: 1, text: other.username)
    expect(filters).to have_dropdown_value("2 out of 5", dropdown_id: "question_#{star.id}")

    filters.type_in_search(respondent.username)
    expect(filters).to have_no_results_message

    filters.click_reset_button
    expect(page).to have_css(".survey-responses-table__open", count: 2)
  end

  it "shows the filters of a link followed from a post" do
    star = survey.survey_fields.second
    path = "/admin/plugins/discourse-surveys/export/#{survey.id}?question_#{star.id}=2"
    visit Fabricate(:post, raw: "[Unhappy people](#{path})").url
    click_link "Unhappy people"

    filters = PageObjects::Components::DFilterControls.new(".d-filter-controls")
    expect(filters).to have_dropdown_value("2 out of 5", dropdown_id: "question_#{star.id}")
    expect(filters).to have_no_results_message
  end
end
