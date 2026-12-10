class WikiUploadsController < ApplicationController
  MAX_BYTES = 10.megabytes
  FILE_TYPES = %w[ image/jpeg image/png image/gif image/webp application/pdf ].freeze

  before_action :require_supervisor, only: :create

  def create
    upload = params[:file]
    unless upload.is_a?(ActionDispatch::Http::UploadedFile) && upload.size.between?(1, MAX_BYTES)
      return render json: { error: "Selecione um arquivo de até 10 MB." }, status: :unprocessable_entity
    end

    type = Marcel::MimeType.for(upload.tempfile)
    unless FILE_TYPES.include?(type)
      return render json: { error: "Envie uma imagem JPG, PNG, GIF, WebP ou um PDF." }, status: :unprocessable_entity
    end

    blob = ActiveStorage::Blob.create_and_upload!(io: upload.tempfile, filename: upload.original_filename,
      content_type: type, identify: false, metadata: { wiki_upload: true, wiki_uploader_id: current_user.id })
    path = wiki_upload_path(blob.signed_id)
    render json: { sgid: blob.attachable_sgid, url: path, href: path }, status: :created
  end

  def show
    blob = ActiveStorage::Blob.find_signed!(params[:signed_id])
    raise ActiveRecord::RecordNotFound unless blob.metadata["wiki_upload"] && can_read?(blob)

    response.headers["Cache-Control"] = "private, no-store"
    send_data blob.download, filename: blob.filename.to_s, type: blob.content_type,
      disposition: blob.image? ? "inline" : "attachment"
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    raise ActiveRecord::RecordNotFound
  end

  private

  def can_read?(blob)
    return true if (current_user.admin? || current_user.supervisor?) && blob.metadata["wiki_uploader_id"] == current_user.id

    articles = ActionText::RichText.where(record_type: "WikiArticle", name: "content")
    blob.attachments.where(record_type: "ActionText::RichText", record_id: articles.select(:id), name: "embeds").exists?
  end
end
