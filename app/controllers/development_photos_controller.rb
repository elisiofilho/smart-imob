class DevelopmentPhotosController < ApplicationController
  before_action :require_supervisor, only: :destroy

  def show
    blob = development.photos_attachments.find(params[:id]).blob
    response.headers["Cache-Control"] = "private, no-store"
    response.headers["X-Content-Type-Options"] = "nosniff"
    send_data blob.download, filename: blob.filename.to_s, type: blob.content_type, disposition: "inline"
  end

  def destroy
    development.with_lock do
      development.photos_attachments.find(params[:id]).purge_later
    end
    redirect_to edit_development_path(development), notice: "Foto removida.", status: :see_other
  end

  private

  def development
    @development ||= Development.find(params[:development_id])
  end
end
