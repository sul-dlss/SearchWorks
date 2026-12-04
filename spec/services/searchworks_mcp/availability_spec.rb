# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SearchworksMcp::Availability do
  describe '.fetch' do
    let(:request_attributes) { { allowed_request_types: ['Hold'], folio_status: 'Checked out' } }
    let(:item) do
      instance_double(
        Holdings::Item,
        live_lookup_item_id: 'item-1', folio_item?: true, suppressed?: false,
        effective_location: instance_double(Folio::Location, details: {}),
        permanent_location: instance_double(Folio::Location, id: 'location-uuid', cached_location_data: {}),
        library: 'SAL3', **request_attributes,
        effective_permanent_location_code: 'SAL3-STACKS', barcode: '36105000000000',
        callnumber: 'PS3545 .I345 Z5'
      )
    end
    let(:location) do
      instance_double(Holdings::Location, code: 'SAL3-STACKS', name: 'Stacks', items: [item])
    end
    let(:library) do
      instance_double(
        Holdings::Library, code: 'SAL3', name: 'Stanford Auxiliary Library 3', locations: [location]
      )
    end
    let(:holdings) { instance_double(Holdings, items: [item], libraries: [library]) }
    let(:online_link) do
      instance_double(
        Links::Link, href: 'https://purl.fdlp.gov/GPO/LPS59339', link_text: 'purl.fdlp.gov', stanford_only?: false
      )
    end
    let(:document) { instance_double(SolrDocument, id: '123', holdings:, preferred_online_links: [online_link]) }
    let(:search_service) { instance_double(Blacklight::SearchService, fetch: document) }
    let(:live_lookup) do
      instance_double(
        LiveLookup,
        records: [
          {
            item_id: 'item-1', due_date: '09/30/2026', status: 'Checked out',
            is_available: false, is_requestable_status: true
          }
        ]
      )
    end

    before do
      allow(document).to receive(:[]).with(:uuid_ssi).and_return('instance-uuid')
      allow(document).to receive(:fetch).with(:holdings_library_code_ssim, []).and_return(['SAL3'])
      allow(SearchworksMcp::SearchServices).to receive(:catalog).and_return(search_service)
      allow(LiveLookup).to receive(:new).with('instance-uuid').and_return(live_lookup)
    end

    it 'returns live availability, request links, and online sources' do
      result = described_class.fetch(id: '123')

      expect(result[:structured_content]).to include(
        id: '123',
        url: 'https://searchworks.stanford.edu/view/123',
        availability: [include(
          item_id: 'item-1', status: 'Checked out', is_available: false,
          is_requestable: true,
          library: 'Stanford Auxiliary Library 3', library_code: 'SAL3',
          location: 'Stacks', location_code: 'SAL3-STACKS', call_number: 'PS3545 .I345 Z5',
          request_url: 'https://host.example.com/requests/new?barcode=36105000000000&item_id=123&origin=SAL3&origin_location=SAL3-STACKS'
        )],
        online_sources: [{ url: 'https://purl.fdlp.gov/GPO/LPS59339', label: 'purl.fdlp.gov', stanford_only: false }]
      )
      expect(result[:structured_content]).to include(live_status: true)
      expect(result.dig(:structured_content, :availability, 0)).not_to have_key(:is_requestable_status)
      expect(result[:text]).to include(
        'item-1: Checked out — Stanford Auxiliary Library 3, Stacks — Call number: PS3545 .I345 Z5',
        'Request: https://host.example.com/requests/new',
        'purl.fdlp.gov: https://purl.fdlp.gov/GPO/LPS59339'
      )
    end

    context 'when the online link is Stanford-only on an EZproxied host' do
      let(:online_link) do
        instance_double(
          Links::Link, href: 'https://aaarjournal.org/article/1', link_text: 'aaarjournal.org', stanford_only?: true
        )
      end

      it 'returns the EZproxy URL, as the web UI does' do
        result = described_class.fetch(id: '123')
        proxied = 'https://stanford.idm.oclc.org/login?qurl=https%3A%2F%2Faaarjournal.org%2Farticle%2F1'

        expect(result.dig(:structured_content, :online_sources, 0)).to eq(
          url: proxied, label: 'aaarjournal.org', stanford_only: true
        )
        expect(result[:text]).to include("aaarjournal.org: #{proxied} (Stanford-only)")
      end
    end

    context 'when the location is pageable' do
      let(:request_attributes) { { allowed_request_types: ['Page'], folio_status: 'Available' } }

      it 'returns the location-level request URL shown by the web application' do
        request_url = described_class.fetch(id: '123').dig(:structured_content, :availability, 0, :request_url)

        expect(request_url).to eq(
          'https://host.example.com/requests/new?item_id=123&origin=SAL3&origin_location=SAL3-STACKS'
        )
      end
    end

    context 'when the item is not requestable' do
      let(:request_attributes) { { allowed_request_types: [], folio_status: 'Available' } }

      it 'omits the request URL and conforms to the output schema' do
        result = described_class.fetch(id: '123')
        output_schema = MCP::Tool::OutputSchema.new(SearchworksMcp::Schemas.availability)

        expect(result.dig(:structured_content, :availability, 0)).to include(is_requestable: false)
        expect(result.dig(:structured_content, :availability, 0)).not_to have_key(:request_url)
        expect { output_schema.validate_result(result[:structured_content]) }.not_to raise_error
      end
    end

    context 'when the record has no physical items' do
      let(:live_lookup) { instance_double(LiveLookup, records: []) }

      it 'still returns the online source' do
        result = described_class.fetch(id: '123')

        expect(result.dig(:structured_content, :online_sources, 0, :url)).to eq('https://purl.fdlp.gov/GPO/LPS59339')
        expect(result[:text]).to include('purl.fdlp.gov: https://purl.fdlp.gov/GPO/LPS59339')
      end
    end

    context 'when the real-time lookup returns only holdings with the placeholder Multi status' do
      let(:holdings) { instance_double(Holdings, items: [], libraries: []) }
      let(:live_lookup) do
        instance_double(
          LiveLookup,
          records: [{ item_id: 'holding-1', due_date: nil, status: 'Multi', is_available: false, is_requestable_status: false }]
        )
      end

      it 'omits the holdings and presents the online sources' do
        result = described_class.fetch(id: '123')

        expect(result[:structured_content]).to include(
          live_status: true, availability: [],
          online_sources: [{ url: 'https://purl.fdlp.gov/GPO/LPS59339', label: 'purl.fdlp.gov', stanford_only: false }]
        )
        expect(result[:text]).to include(
          'has no physical items to check; it is available online',
          'purl.fdlp.gov: https://purl.fdlp.gov/GPO/LPS59339'
        )
        expect(result[:text]).not_to include('Multi')
      end
    end

    context 'when the real-time lookup fails' do
      before do
        allow(live_lookup).to receive(:records).and_raise(FolioClient::Error, 'timeout')
        allow(SearchworksMcp).to receive(:report_exception)
      end

      it 'falls back to the indexed item status' do
        result = described_class.fetch(id: '123')

        expect(result).not_to include(error: true)
        expect(result[:structured_content]).to include(
          live_status: false,
          availability: [include(
            item_id: 'item-1', status: 'Checked out', is_available: false, is_requestable: true,
            library: 'Stanford Auxiliary Library 3', location: 'Stacks', call_number: 'PS3545 .I345 Z5'
          )]
        )
        expect(result[:text]).to include('item-1: Checked out', 'may be out of date')
        expect(SearchworksMcp).to have_received(:report_exception)
      end
    end

    context 'when the record has no FOLIO instance (e.g. an SDR-only record)' do
      let(:holdings) { instance_double(Holdings, items: [], libraries: []) }

      before do
        allow(document).to receive(:[]).with(:uuid_ssi).and_return(nil)
        allow(SearchworksMcp).to receive(:report_exception)
      end

      it 'skips the live lookup without reporting an error' do
        result = described_class.fetch(id: '123')

        expect(LiveLookup).not_to have_received(:new)
        expect(SearchworksMcp).not_to have_received(:report_exception)
        expect(result).not_to include(error: true)
        expect(result[:structured_content]).to include(live_status: false, availability: [])
        expect(result[:text]).to include('has no physical items to check; it is available online')
      end
    end

    context 'when the record has too many items to list' do
      let(:items) { Array.new(described_class::MAX_ITEMS + 1) { item } }
      let(:location) do
        instance_double(Holdings::Location, code: 'SAL3-STACKS', name: 'Stacks', items:)
      end
      let(:holdings) { instance_double(Holdings, items:, libraries: [library]) }

      it 'skips the live lookup and directs the user to the record page' do
        result = described_class.fetch(id: '123')
        output_schema = MCP::Tool::OutputSchema.new(SearchworksMcp::Schemas.availability)

        expect(LiveLookup).not_to have_received(:new)
        expect(result[:structured_content]).to include(
          id: '123', url: 'https://searchworks.stanford.edu/view/123', too_many_items: true,
          item_count: 51, availability: [],
          locations: [{ library: 'Stanford Auxiliary Library 3', location: 'Stacks', item_count: 51 }]
        )
        expect(result[:text]).to include(
          'has 51 items', 'Direct the user to https://searchworks.stanford.edu/view/123',
          '- Stanford Auxiliary Library 3, Stacks (51 items)',
          'purl.fdlp.gov: https://purl.fdlp.gov/GPO/LPS59339'
        )
        expect(result[:text]).not_to include('may be out of date')
        expect { output_schema.validate_result(result[:structured_content]) }.not_to raise_error
      end
    end

    it 'returns a model-visible error when the record does not exist' do
      allow(search_service).to receive(:fetch).and_raise(Blacklight::Exceptions::RecordNotFound)

      result = described_class.fetch(id: 'missing')

      expect(result).to include(error: true, text: 'No catalog record found for id missing.')
    end

    it 'returns a model-visible error when availability cannot be retrieved' do
      allow(SearchworksMcp::SearchServices).to receive(:catalog).and_raise(StandardError, 'private backend details')
      allow(SearchworksMcp).to receive(:report_exception)

      result = described_class.fetch(id: '123')

      expect(result).to include(error: true)
      expect(result[:text]).to eq('Availability information is temporarily unavailable.')
      expect(result.to_json).not_to include('private backend details')
    end
  end
end
