# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Bot challenge for the article modal forms' do
  before do
    allow(BotChallengePage::BotChallengePageController.bot_challenge_config).to receive(:enabled).and_return(true)
    stub_article_service(docs: StubArticleService::SAMPLE_RESULTS.first(1))
    allow(Eds::Session).to receive(:new).and_call_original
  end

  {
    'email' => '/articles/email?id=edsnop__edsnop.I029229706.00',
    'citation' => '/articles/edsgpr__edsgpr.ocn797190808/citation'
  }.each do |form, path|
    context "with the #{form} form" do
      it 'challenges a direct (non-modal) request before talking to EDS' do
        get path, headers: { 'REMOTE_ADDR' => '8.8.8.8' }

        expect(response.body).to include 'cf-turnstile'
        expect(Eds::Session).not_to have_received(:new)
      end

      it 'does not challenge the modal (XHR) request' do
        get path, headers: { 'REMOTE_ADDR' => '8.8.8.8' }, xhr: true

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include 'cf-turnstile'
      end
    end
  end
end
