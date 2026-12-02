# frozen_string_literal: true

# Provides the helper used by catalog/index.json.jbuilder to wrap documents
# for the JSON response (consumed by Bento).
module JsonDocumentResponse
  extend ActiveSupport::Concern

  included do
    helper_method :augment_solr_document_json_response
  end

  private

  def augment_solr_document_json_response(documents)
    documents.map do |document|
      JsonResultsDocumentPresenter.new(document)
    end
  end
end
