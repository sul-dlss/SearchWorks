# frozen_string_literal: true

module SearchworksMcp
  # Records shelved near a catalog record in call number order, as in "Browse nearby" on the record page.
  # Items close together in call number space tend to be on related topics.
  module BrowseNearby
    extend self

    DEFAULT_ROWS = 12
    MAX_ROWS = 24
    MAX_CALL_NUMBER_LENGTH = 100
    DISABLED_MESSAGE = "Browse nearby is not currently enabled."

    INPUT_SCHEMA = {
      properties: {
        id: {
          type: "string",
          description: "Catalog record id returned by catalog_search_tool",
          minLength: 1, maxLength: MAX_ID_LENGTH
        },
        call_number: {
          type: "string",
          description: "Which of the record's call numbers to browse around, from call_numbers in a previous " \
                       "browse_nearby response. Defaults to the record's preferred call number.",
          minLength: 1, maxLength: MAX_CALL_NUMBER_LENGTH
        },
        rows: {
          type: "integer",
          description: "Number of nearby records to return, split before and after the record (defaults to " \
                       "#{DEFAULT_ROWS}, max #{MAX_ROWS})",
          minimum: 2, maximum: MAX_ROWS
        }
      },
      required: ["id"],
      additionalProperties: false
    }.freeze

    OUTPUT_SCHEMA = {
      properties: {
        id: { type: "string" },
        url: { type: "string" },
        call_number: { type: "string", description: "The call number browsed around" },
        call_numbers: {
          type: "array", items: { type: "string" },
          description: "All of the record's browseable call numbers; pass one as call_number to browse around it instead"
        },
        browse_url: { type: "string", description: "SearchWorks page for browsing further along the shelf" },
        results: {
          type: "array",
          description: "Records in call number order, before and after the record",
          items: {
            type: "object",
            properties: {
              id: { type: "string" },
              title: { type: "string" },
              author: { type: "string" },
              publication_year: { type: "string" },
              call_number: { type: "string" },
              url: { type: "string" },
              current: { type: "boolean", description: "True for the record that was browsed around" }
            },
            required: %w[id title call_number url current]
          }
        }
      },
      required: %w[id url call_number call_numbers browse_url results]
    }.freeze

    def available?(document)
      Settings.browse_nearby.enabled && document.browseable_spines.present?
    end

    # Points get_catalog_record clients at this tool for related materials.
    def lookup_hint(document)
      {
        tool: Tools::BROWSE_NEARBY[:name],
        id: document.id.to_s,
        instruction: "Call browse_nearby with id #{document.id} to find records shelved nearby in call number " \
                     "order. Nearby records are usually on related topics; use them when the user wants related " \
                     "or similar material, or more on this subject."
      }
    end

    def fetch(id:, call_number: nil, rows: DEFAULT_ROWS, controller: nil)
      return ToolResult.failure(DISABLED_MESSAGE) unless Settings.browse_nearby.enabled

      search_service = SearchServices.catalog(controller)
      document = search_service.fetch(id)
      spine = select_spine(document, call_number)
      return ToolResult.failure("Catalog record #{id} has no call number to browse nearby.") unless spine

      spines = NearbyOnShelf.around_spine(spine, search_service:, per: rows.to_i.clamp(2, MAX_ROWS))
      result = response(document, spine, spines)
      ToolResult.success(text(result), result)
    rescue Blacklight::Exceptions::RecordNotFound
      ToolResult.failure("No catalog record found for id #{id}.")
    rescue StandardError => e
      ToolResult.internal_error(e, public_message: "Browse nearby is temporarily unavailable.")
    end

    private

    # Same choice as BrowseController: the requested call number, else the preferred item's, else the first.
    def select_spine(document, call_number)
      spines = document.browseable_spines
      spines.find { |spine| spine.base_callnumber == call_number } ||
        (document.preferred_item && spines.find { |spine| spine.base_callnumber == document.preferred_item.truncated_callnumber }) ||
        spines.first
    end

    def response(document, spine, spines)
      {
        id: document.id.to_s,
        url: Urls.catalog(document.id),
        call_number: spine.base_callnumber,
        call_numbers: document.browseable_spines.filter_map(&:base_callnumber).uniq,
        browse_url: Urls.browse(document.id, spine.base_callnumber),
        results: spines.filter_map { |nearby| nearby_record(nearby, document) }
      }
    end

    def nearby_record(spine, original)
      nearby = spine.document
      return unless nearby

      {
        id: nearby.id.to_s,
        title: TextFormat.first_value(nearby, %w[title_display title_full_display]) || "Untitled",
        author: TextFormat.first_value(nearby, %w[author_person_display author_corp_display author_meeting_display]),
        publication_year: TextFormat.first_value(nearby, %w[pub_date pub_year_tisim])&.to_s,
        call_number: spine.callnumber,
        url: Urls.catalog(nearby.id),
        current: nearby.id.to_s == original.id.to_s
      }.compact
    end

    def text(result)
      lines = ["Records shelved near #{result[:call_number]} (#{result[:url]}):"]
      result[:results].each do |record|
        details = [record[:author], record[:publication_year]].compact.join(", ")
        marker = record[:current] ? " [this record]" : ""
        lines << "- #{record[:call_number]} — #{record[:title]}#{" (#{details})" if details.present?}#{marker}: #{record[:url]}"
      end
      other_call_numbers = result[:call_numbers] - [result[:call_number]]
      lines << "Other call numbers on this record that can be browsed: #{other_call_numbers.join('; ')}" if other_call_numbers.any?
      lines << "Browse further on the shelf: #{result[:browse_url]}"
      lines.join("\n")
    end
  end
end
