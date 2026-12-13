module PaginatedResponses
  extend ActiveSupport::Concern

  include Pagy::Method

  PAGINATION_KEYS = %i[page limit count last previous next].freeze

  private
    def render_paginated(collection, &serialize)
      pagination, records = pagy(collection)
      render json: { data: records.map(&serialize), pagination: pagination.data_hash(data_keys: PAGINATION_KEYS) }
    end
end
