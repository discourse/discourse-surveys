# frozen_string_literal: true

describe CurrentUserSerializer do
  fab!(:group)
  fab!(:member) { Fabricate(:user, groups: [group]) }
  fab!(:other_user, :user)

  before do
    enable_current_plugin
    SiteSetting.surveys_allowed_groups = group.id.to_s
  end

  def can_create_survey?(user)
    described_class.new(user, scope: user.guardian, root: false).as_json[:can_create_survey]
  end

  it "tells only members of an allowed group that they can create a survey" do
    expect(can_create_survey?(member)).to eq(true)
    expect(can_create_survey?(other_user)).to eq(false)
  end
end
