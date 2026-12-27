# One page per room type (/habitaciones/doble), so each can rank for its own
# searches. Grouped by type rather than one page per Room record: the records
# for 2, 3 and 4 guests in a double are the same room at different prices, and
# near-identical pages would compete with each other in search results.
class RoomTypesController < ApplicationController
  def show
    @type, config = Room::TYPES.find { |_, meta| meta[:slug] == params[:slug] }
    @rooms = Room.of_type(@type).with_attached_photos.order(:position, :id).to_a
    raise ActiveRecord::RecordNotFound if @rooms.empty?

    seo_canonical { |options| room_type_url(config[:slug], **options) }
    @seo_description = t("room_types.#{@type}.description")
    photo = @rooms.flat_map { |room| room.photos.to_a }.first
    @seo_image = helpers.og_crop(photo) if photo
  end
end
