class DevelopmentsController < ApplicationController
  before_action :require_supervisor, except: %i[ index show ]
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
    @development = Development.new
    persist_development(:new)
  end

  def update
    @development.with_lock { persist_development(:edit) }
  end

  private

  def load_development
    @development = Development.find(params[:id])
  end

  def development_params
    params.expect(development: [ :name, :address, :location, :builder_or_owner, :unit_types, :price_range,
                                 :delivered, :delivery_on, :materials_links_text, :notes, photos: [] ])
  end

  def persist_development(template)
    attributes = development_params
    @development.assign_attributes(attributes.except(:photos))
    uploads = Array(attributes[:photos]).compact_blank

    if valid_photo_uploads?(uploads)
      @development.photos = @development.photos.blobs.to_a + uploads if uploads.any?
      return redirect_to @development, notice: "Empreendimento salvo.", status: :see_other if @development.save
    end

    render template, status: :unprocessable_entity
  end

  def valid_photo_uploads?(uploads)
    if uploads.size > Development::MAX_PHOTOS_PER_UPLOAD
      @development.errors.add(:base, "Envie até 10 fotos por vez.")
    elsif uploads.any? { |upload| !valid_photo?(upload) }
      @development.errors.add(:base, "Envie fotos JPG, PNG, WebP ou GIF de até 10 MB cada.")
    end

    @development.errors.empty?
  end

  def valid_photo?(upload)
    upload.is_a?(ActionDispatch::Http::UploadedFile) &&
      upload.size.between?(1, Development::MAX_PHOTO_BYTES) &&
      Development::PHOTO_TYPES.include?(Marcel::MimeType.for(upload.tempfile))
  end
end
