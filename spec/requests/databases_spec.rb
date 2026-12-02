# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Databases' do
  describe 'JSON search results' do
    it 'renders the documents' do
      get '/databases.json', params: { f: { db_az_subject: ['American History'] } }

      expect(response).to have_http_status :ok
      docs = response.parsed_body.dig('response', 'docs')
      expect(docs).to be_present
      expect(docs.first).to include('id')
    end
  end
end
