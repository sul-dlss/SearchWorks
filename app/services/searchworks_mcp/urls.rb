# frozen_string_literal: true

module SearchworksMcp
  # Canonical public SearchWorks URLs that tools return for citation.
  module Urls
    module_function

    BASE_URL = "https://searchworks.stanford.edu"

    def catalog(id)
      "#{BASE_URL}/view/#{ERB::Util.url_encode(id.to_s)}"
    end

    # The full-page "Browse nearby" shelf view around one of a record's call numbers
    def browse(id, call_number)
      "#{BASE_URL}/browse?#{{ start: id.to_s, call_number:, view: 'gallery' }.to_query}"
    end

    def article(id)
      "#{BASE_URL}/articles/#{ERB::Util.url_encode(id.to_s)}"
    end

    # The SearchWorks results page for a catalog search, given its Blacklight params
    def catalog_search(params)
      "#{BASE_URL}/?#{params.to_query}"
    end

    # The SearchWorks articles results page for an article search, given its Blacklight params
    def article_search(params)
      "#{BASE_URL}/articles?#{params.to_query}"
    end
  end
end
