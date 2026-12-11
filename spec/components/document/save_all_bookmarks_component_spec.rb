# frozen_string_literal: true

require "rails_helper"

RSpec.describe Document::SaveAllBookmarksComponent, type: :component do
  before do
    render_inline(described_class.new(documents_selector: '#documents'))
  end

  it 'gathers analytics' do
    expect(page).to have_css '[data-controller~="analytics"][data-analytics-category-value="bookmark-save-all"]'
    expect(page).to have_css 'button[data-action~="click->analytics#trackEvent"]', visible: :all
  end
end
