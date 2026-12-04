# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Requesting an article EDS does not have' do
  before do
    stub_article_service(docs: StubArticleService::SAMPLE_RESULTS.first(1))
    allow_any_instance_of(Eds::Repository).to receive(:find_by_ids) # rubocop:disable RSpec/AnyInstance
      .and_raise(Blacklight::Exceptions::RecordNotFound)
  end

  it 'responds to the email form with a 404' do
    get '/articles/email', params: { id: 'edsnop__edsnop.I031211931.00' }, xhr: true

    expect(response).to have_http_status(:not_found)
  end

  it 'responds to the citation modal with a 404' do
    get '/articles/edsgpr__edsgpr.ocn797190808/citation', xhr: true

    expect(response).to have_http_status(:not_found)
  end
end
