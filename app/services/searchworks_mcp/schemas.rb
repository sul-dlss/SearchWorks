# frozen_string_literal: true

module SearchworksMcp
  # JSON output schemas for MCP tool responses.
  module Schemas
    SEARCH_RESULT = {
      type: "object",
      properties: {
        id: { type: "string" },
        title: { type: "string" },
        url: { type: "string" }
      },
      required: %w[id title url]
    }.freeze

    AVAILABILITY_LOOKUP = {
      type: "object",
      description: "Required follow-up for availability, location, and request links; only when there are 20 or fewer results",
      properties: {
        tool: { type: "string" },
        id: { type: "string" },
        instruction: { type: "string" }
      },
      required: %w[tool id instruction]
    }.freeze

    CATALOG_SEARCH_RESULT = {
      type: "object",
      properties: SEARCH_RESULT[:properties].merge(
        matched_text: {
          type: "array",
          items: { type: "string" },
          description: "Snippets of the record text that matched the query, with matching terms wrapped in **. " \
                       "Use these to explain why the record was found."
        },
        availability_lookup: AVAILABILITY_LOOKUP
      ),
      required: SEARCH_RESULT[:required]
    }.freeze

    AVAILABILITY_ITEM = {
      type: "object",
      properties: {
        item_id: { type: %w[string null] },
        due_date: { type: %w[string null] },
        status: { type: %w[string null] },
        is_available: { type: %w[boolean null] },
        is_requestable: { type: "boolean", description: "Whether a direct request URL is available" },
        library: { type: "string" },
        library_code: { type: "string" },
        location: { type: "string" },
        location_code: { type: "string" },
        call_number: {
          type: "string",
          description: "Shelf call number. Present it with the location so the user can find the item in the library."
        },
        request_url: {
          type: "string",
          description: "Direct request link. Present this URL to the user so they can request the material."
        }
      }
    }.freeze

    ONLINE_SOURCE = {
      type: "object",
      properties: {
        url: { type: "string" },
        label: { type: "string" },
        stanford_only: { type: "boolean" }
      },
      required: %w[url label stanford_only]
    }.freeze

    WITHOUT_FILTERS = {
      type: "object",
      description: "Present only when filters returned no results: the total and facets without filters, for choosing valid filters.",
      properties: { total: { type: "integer" }, facets: { type: "object" } },
      required: %w[total facets]
    }.freeze

    def self.catalog_search
      {
        properties: {
          query: { type: "string" },
          search_field: { type: "string" },
          filters: { type: "object" },
          total: { type: "integer" }, **Paging::OUTPUT_PROPERTIES,
          search_url: { type: "string", description: "SearchWorks results page listing every result for this search" },
          results: { type: "array", items: CATALOG_SEARCH_RESULT },
          facets: { type: "object" },
          without_filters: WITHOUT_FILTERS
        },
        required: %w[query search_field filters total page total_pages search_url results facets]
      }
    end

    def self.article_search
      {
        properties: {
          query: { type: "string" },
          search_field: { type: "string" },
          filters: { type: "object" },
          total: { type: "integer" }, **Paging::OUTPUT_PROPERTIES,
          search_url: { type: "string", description: "SearchWorks results page listing every result for this search" },
          results: { type: "array", items: SEARCH_RESULT },
          facets: { type: "object" },
          without_filters: WITHOUT_FILTERS,
          warnings: { type: "array", items: { type: "string" }, description: "Filters that EDS ignored" }
        },
        required: %w[query search_field filters total page total_pages search_url results facets]
      }
    end

    def self.record
      {
        properties: {
          id: { type: "string" },
          title: { type: "string" },
          url: { type: "string" },
          metadata: { type: "object" }
        },
        required: %w[id title url metadata]
      }
    end

    def self.availability
      {
        properties: {
          id: { type: "string" },
          url: { type: "string" },
          live_status: {
            type: "boolean",
            description: "False when current status was not retrieved; any statuses are from the last catalog update"
          },
          too_many_items: {
            type: "boolean",
            description: "True when the record has too many items to list (e.g. a serial); availability is then " \
                         "empty and the user should be directed to url"
          },
          item_count: { type: "integer" },
          availability: { type: "array", items: AVAILABILITY_ITEM },
          locations: {
            type: "array",
            description: "Item counts per location, returned only when too_many_items is true",
            items: {
              type: "object",
              properties: {
                library: { type: "string" },
                location: { type: "string" },
                item_count: { type: "integer" }
              },
              required: %w[library location item_count]
            }
          },
          online_sources: { type: "array", items: ONLINE_SOURCE }
        },
        required: %w[id url live_status availability online_sources]
      }
    end
  end
end
