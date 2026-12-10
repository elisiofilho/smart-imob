class ProfilePhotosController < ApplicationController
  def show
    return head :not_found unless current_user.profile_photo.attached?

    photo = current_user.profile_photo.blob
    response.headers["Cache-Control"] = "private, no-store"
    response.headers["X-Content-Type-Options"] = "nosniff"
    send_data photo.download, filename: photo.filename.to_s, type: photo.content_type, disposition: "inline"
  end
end
