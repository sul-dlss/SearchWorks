# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SearchworksMcp::BrowseNearby do
  def spine_data(lopped, full = lopped)
    { lopped_callnumber: lopped, callnumber: full, shelfkey: lopped.downcase, reverse_shelfkey: lopped.reverse, scheme: 'LC' }
  end

  let(:document) do
    SolrDocument.new(
      id: '123', title_display: 'The record',
      browse_nearby_struct: [spine_data('QA76 .A1', 'QA76 .A1 V.1'), spine_data('Z699 .B2')]
    )
  end
  let(:before_doc) do
    SolrDocument.new(id: '100', title_display: 'Shelved before', author_person_display: ['An Author'], pub_date: '1999',
                     browse_nearby_struct: [spine_data('QA75 .Z9')])
  end
  let(:after_doc) do
    SolrDocument.new(id: '200', title_display: 'Shelved after', browse_nearby_struct: [spine_data('QA77 .C3')])
  end
  let(:search_service) { instance_double(Blacklight::SearchService, fetch: document) }

  before do
    allow(SearchworksMcp::SearchServices).to receive(:catalog).and_return(search_service)
    allow(NearbyOnShelf).to receive(:around_spine).and_return(
      [before_doc.browseable_spines.first, document.browseable_spines.first, after_doc.browseable_spines.first]
    )
  end

  describe '.fetch' do
    it 'returns records shelved around the call number, in order, and conforms to the output schema' do
      result = described_class.fetch(id: '123')
      content = result[:structured_content]

      expect(content).to include(
        id: '123',
        url: 'https://searchworks.stanford.edu/view/123',
        call_number: 'QA76 .A1',
        call_numbers: ['QA76 .A1', 'Z699 .B2'],
        browse_url: 'https://searchworks.stanford.edu/browse?call_number=QA76+.A1&start=123&view=gallery'
      )
      expect(content[:results].pluck(:id)).to eq %w[100 123 200]
      expect(content[:results].first).to eq(
        id: '100', title: 'Shelved before', author: 'An Author', publication_year: '1999',
        call_number: 'QA75 .Z9', url: 'https://searchworks.stanford.edu/view/100', current: false
      )
      expect(content[:results].second).to include(current: true, call_number: 'QA76 .A1 V.1')
      expect { MCP::Tool::OutputSchema.new(SearchworksMcp::BrowseNearby::OUTPUT_SCHEMA).validate_result(content) }.not_to raise_error
      expect(NearbyOnShelf).to have_received(:around_spine).with(document.browseable_spines.first, search_service:, per: 12)

      expect(result[:text]).to include(
        'Records shelved near QA76 .A1',
        '- QA75 .Z9 — Shelved before (An Author, 1999): https://searchworks.stanford.edu/view/100',
        '[this record]',
        'Other call numbers on this record that can be browsed: Z699 .B2'
      )
    end

    it 'browses around a requested call number and bounds rows' do
      described_class.fetch(id: '123', call_number: 'Z699 .B2', rows: 500)

      expect(NearbyOnShelf).to have_received(:around_spine).with(document.browseable_spines.second, search_service:, per: 24)
    end

    it 'fails when the record has no call number to browse' do
      allow(search_service).to receive(:fetch).and_return(SolrDocument.new(id: '9'))

      result = described_class.fetch(id: '9')

      expect(result[:error]).to be_present
      expect(result[:text]).to include('no call number to browse')
    end
  end

  describe 'get_catalog_record hint' do
    it 'directs clients to browse_nearby for related material when the record has a call number' do
      result = SearchworksMcp::CatalogRecord.fetch(id: '123')

      expect(result.dig(:structured_content, :related_lookup)).to include(tool: 'browse_nearby', id: '123')
      expect(result[:text]).to include('For topically related material: Call browse_nearby with id 123')
      expect { MCP::Tool::OutputSchema.new(SearchworksMcp::CatalogRecord.output_schema).validate_result(result[:structured_content]) }.not_to raise_error
    end

    it 'omits the hint when there is no call number to browse' do
      allow(search_service).to receive(:fetch).and_return(SolrDocument.new(id: '9', title_display: 'No shelf'))

      result = SearchworksMcp::CatalogRecord.fetch(id: '9')

      expect(result[:structured_content]).not_to have_key(:related_lookup)
      expect(result[:text]).not_to include('browse_nearby')
    end
  end
end
