# One page per room type — the page a search for "habitación doble en
# Querétaro" can land on, rather than a card inside the homepage.
class RoomsController < ApplicationController
  def show
    @room = Room.with_attached_photos.find(params[:id])

    # /rooms/3, /rooms/3-old-name and the like all reach this room; only the
    # canonical spelling stays, as a permanent redirect so links and ranking
    # follow it.
    return redirect_to(room_path(@room), status: :moved_permanently) if params[:id] != @room.to_param

    seo_canonical { |options| room_url(@room, **options) }
    @offer = Offer.visible.ordered.room_kind.find_by(room_id: @room.id)
    @other_rooms = Room.where.not(id: @room.id).order(:position, :id)
    @seo_full_title = t("seo.room_title", room: helpers.strip_tags(@room.name.to_s))
    @seo_description = helpers.room_seo_description(@room)
    @seo_image = helpers.og_crop(@room.photos.first) if @room.photos.attached?
  end
end
