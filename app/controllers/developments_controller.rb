class DevelopmentsController < ApplicationController
  before_action :require_manager, except: %i[ index show ]
  before_action :load_development, only: %i[ show edit update ]

  def index
    @query = params[:q].to_s.strip
    @developments = Development.order(:name, :id)
    @developments = @developments.search(@query) if @query.present?
  end

  def show
  end

  def new
    @development = Development.new
  end

  def edit
  end

  def create
    @development = Development.new(development_params)
    save_development(:new)
  end

  def update
    @development.assign_attributes(development_params)
    save_development(:edit)
  end

  private

  def load_development
    @development = Development.find(params[:id])
  end

  def development_params
    params.expect(development: [ :name, :address, :location, :builder_or_owner, :unit_types, :price_range,
                                 :delivered, :delivery_on, :materials_links_text, :notes ])
  end

  def save_development(template)
    if @development.save
      redirect_to @development, notice: "Empreendimento salvo.", status: :see_other
    else
      render template, status: :unprocessable_entity
    end
  end
end
