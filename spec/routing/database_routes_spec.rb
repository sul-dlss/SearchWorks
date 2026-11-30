# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Database Routing' do
  it 'routes /databases to the index' do
    expect(get('/databases')).to route_to(controller: 'databases', action: 'index')
  end

  it 'routes the opensearch description' do
    expect(get('/databases/opensearch.xml')).to route_to(controller: 'databases', action: 'opensearch', format: 'xml')
  end

  it 'routes facets' do
    expect(get('/databases/facet/db_az_subject')).to route_to(controller: 'databases', action: 'facet', id: 'db_az_subject')
  end

  it 'routes tracking' do
    expect(post('/databases/1234/track')).to route_to(controller: 'databases', action: 'track', id: '1234')
  end
end
