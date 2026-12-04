# frozen_string_literal: true

module SearchworksMcp
  # Detailed bibliographic metadata for a single catalog record.
  module CatalogRecord
    extend self

    # Keys of a summary_struct/toc_struct entry that hold text
    STRUCT_TEXT_KEYS = %i[fields vernacular unmatched_vernacular].freeze

    def output_schema
      related_lookup = Schemas::AVAILABILITY_LOOKUP.merge(description: "Present when the record has a call number: how to find topically related material")
      Schemas.record.deep_merge(properties: { related_lookup: })
    end

    def fetch(id:, controller: nil)
      document = SearchServices.catalog(controller).fetch(id)
      result = {
        id: document.id.to_s,
        title: scalar(document, "title_display", "title_full_display") || "Untitled",
        url: Urls.catalog(document.id),
        metadata: metadata(document)
      }
      result[:related_lookup] = BrowseNearby.lookup_hint(document) if BrowseNearby.available?(document)

      ToolResult.success(text(result), result)
    rescue StandardError => e
      ToolResult.internal_error(e, public_message: "Catalog record retrieval is temporarily unavailable.")
    end

    private

    def text(result)
      text = TextFormat.record(result)
      text += "\n\nFor topically related material: #{result.dig(:related_lookup, :instruction)}" if result[:related_lookup]
      text
    end

    def metadata(document)
      {
        authors: values(document, "author_person_full_display", "author_person_display", "author_corp_display"),
        formats: values(document, "format_hsim", "format", "format_main_ssim"),
        publication: scalar(document, "imprint_display"),
        publication_years: values(document, "pub_year_tisim", "pub_date"),
        languages: values(document, "language"),
        subjects: values(document, "subject_all_search", "topic_facet"),
        genres: values(document, "genre_ssim"),
        call_numbers: values(document, "callnum_display", "callnum_search"),
        isbn: values(document, "isbn_display"),
        oclc: values(document, "oclc"),
        summaries: structured_text(document["summary_struct"]),
        contents: structured_text(document["toc_struct"])
      }.compact_blank
    end

    def scalar(document, *fields)
      values(document, *fields).first
    end

    def values(document, *fields)
      fields.lazy.map { |field| Array(document[field]).compact_blank }.find(&:present?) || []
    end

    # Flattens summary_struct/toc_struct entries into "Label: text" strings. Each entry has a label and
    # fields: summary fields are { field: [...], vernacular: "..." } hashes; TOC fields are lists of
    # contents items. Both may also carry vernacular and unmatched_vernacular text.
    def structured_text(value)
      Array(value).flat_map do |entry|
        next Array(struct_text(entry)) unless entry.is_a?(Hash)

        label = struct_key(entry, :label)
        texts = STRUCT_TEXT_KEYS.flat_map { |key| Array(struct_key(entry, key)) }
        texts.filter_map { |field| struct_text(field, " -- ") }.map { |text| [label, text].compact_blank.join(": ") }
      end
    end

    # Text of a struct field. Arrays are contents items (joined with separator), or the parts of a
    # summary; hashes are summary fields or tagged values like { link: url } and { source: text }.
    def struct_text(field, separator = " ")
      text = case field
             when Hash
               if field.key?(:field) || field.key?("field")
                 [struct_text(struct_key(field, :field)), struct_text(struct_key(field, :vernacular))].compact.join(" / ")
               else
                 field.values.filter_map { |value| struct_text(value) }.join(" ")
               end
             when Array
               field.filter_map { |item| struct_text(item) }.join(separator)
             else
               field.to_s
             end
      text.squish.presence
    end

    def struct_key(hash, key)
      hash[key] || hash[key.to_s]
    end
  end
end
