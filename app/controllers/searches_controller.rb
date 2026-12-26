class SearchesController < AuthenticatedController
  def show
    authorize :search
    search = SocietySearch.new(Current.society, params[:q], full_kyc: policy(:search).full_kyc?)
    render json: { hits: search.hits.map { |hit| hit_json(hit) } }
  end

  private
    def hit_json(hit)
      json = { kind: hit.kind, id: hit.record.id, title: hit.title, subtitle: hit.subtitle, matched_on: hit.matched_on }
      hit.kind == :ledger ? json.merge(code: hit.record.code) : json
    end
end
