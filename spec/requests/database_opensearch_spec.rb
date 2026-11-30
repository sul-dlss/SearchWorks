# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Database opensearch description' do
  it 'renders the opensearch description document' do
    get '/databases/opensearch.xml'

    expect(response).to have_http_status :ok
    expect(response.body).to include 'OpenSearchDescription'
  end
end
