# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Bot challenge for the article email form' do
  before do
    allow(BotChallengePage::BotChallengePageController.bot_challenge_config).to receive(:enabled).and_return(true)
    stub_article_service(docs: StubArticleService::SAMPLE_RESULTS.first(1))
    allow(Eds::Session).to receive(:new).and_call_original
  end

  it 'challenges a direct (non-modal) request before talking to EDS' do
    get '/articles/email', params: { id: 'edsnop__edsnop.I029229706.00' }, headers: { 'REMOTE_ADDR' => '8.8.8.8' }

    expect(response.body).to include 'cf-turnstile'
    expect(Eds::Session).not_to have_received(:new)
  end

  it 'does not challenge the modal (XHR) request' do
    get '/articles/email', params: { id: 'edsnop__edsnop.I029229706.00' },
                           headers: { 'REMOTE_ADDR' => '8.8.8.8' }, xhr: true

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include 'cf-turnstile'
    expect(response.body).to include 'email_form'
  end
end
