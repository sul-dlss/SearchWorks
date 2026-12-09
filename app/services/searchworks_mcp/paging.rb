# frozen_string_literal: true

module SearchworksMcp
  # Page size and page number handling shared by the catalog and article search tools, so clients can
  # retrieve every result of a search rather than only the first page.
  module Paging
    module_function

    DEFAULT_ROWS = 20
    # Blacklight's default max_per_page; EDS accepts the same maximum
    MAX_ROWS = 100

    INPUT_PROPERTIES = {
      rows: {
        type: "integer",
        description: "Number of results per page (defaults to #{DEFAULT_ROWS}, max #{MAX_ROWS}). " \
                     "Use a larger page size when the user wants a complete list.",
        minimum: 1,
        maximum: MAX_ROWS
      },
      page: {
        type: "integer",
        description: "Page of results to return, starting at 1 (defaults to 1)",
        minimum: 1
      }
    }.freeze

    OUTPUT_PROPERTIES = {
      page: { type: "integer" },
      total_pages: { type: "integer" }
    }.freeze

    def rows(value)
      value.to_i.clamp(1, MAX_ROWS)
    end

    def page(value)
      [value.to_i, 1].max
    end

    def total_pages(total, rows)
      (total.to_f / rows).ceil
    end

    def summary(total:, page:, rows:, shown:)
      first = ((page - 1) * rows) + 1
      pages = total_pages(total, rows)
      text = "Showing results #{first}-#{first + shown - 1} of #{total} (page #{page} of #{pages})."
      text += " Call this tool again with page: #{page + 1} for more." if page < pages
      text
    end
  end
end
