class Room < ApplicationRecord
  extend Mobility
  translates :name, :badge, :button_name, :price, backend: :key_value, type: :string
  translates :description, :features, backend: :key_value, type: :text

  has_many_attached :photos

  # A room offer is defined by its room, so it goes away with it.
  has_many :offers, dependent: :destroy

  BOOKING_PLATFORMS = {
    "custom" => { label: "Personalizado", icon: "fa-solid fa-calendar-check", default_button_name: "Reservar" },
    "airbnb" => { label: "Airbnb", icon: "fa-brands fa-airbnb", default_button_name: "Reservar en Airbnb" },
    "whatsapp" => { label: "WhatsApp", icon: "fa-brands fa-whatsapp", default_button_name: "Reservar por WhatsApp" },
    "booking" => { label: "Booking.com", icon: "fa-solid fa-hotel", default_button_name: "Reservar en Booking.com" }
  }.freeze

  # Each type has a page of its own (see RoomTypesController). `match` is how a
  # room is classified from its Spanish name when no type is chosen.
  TYPES = {
    "single" => { slug: "sencilla", label: "Sencilla", max_guests: 2, match: /sencill|individual/i },
    "double" => { slug: "doble", label: "Doble", max_guests: 4, match: /doble/i },
    "family" => { slug: "familiar", label: "Familiar", max_guests: 6, match: /familiar/i }
  }.freeze

  scope :of_type, ->(type) { where(room_type: type) }

  before_validation { self.room_type = room_type.presence || inferred_type }

  validates :room_type, inclusion: { in: TYPES.keys }, allow_nil: true
  validates :booking_platform, inclusion: { in: BOOKING_PLATFORMS.keys }

  # The types that have at least one room, in page order. A type without rooms
  # has no page, so it is left out of links and the sitemap.
  def self.published_types
    TYPES.keys & distinct.pluck(:room_type)
  end

  def inferred_type
    spanish_name = Mobility.with_locale(:es) { name }.to_s
    TYPES.find { |_, meta| spanish_name.match?(meta[:match]) }&.first
  end

  def type_slug = TYPES.dig(room_type, :slug)

  def feature_list
    features.to_s.split("\n").map(&:strip).reject(&:empty?)
  end

  # "2 camas matrimoniales", from the feature line that mentions the beds.
  def beds = feature_list.find { |line| line.match?(/\b(camas?|beds?)\b/i) }&.downcase

  # Room#price is free text ("$850", "Desde $1,200 / noche"); this is the
  # first amount in it.
  def price_amount
    price.to_s[/\d[\d,]*(?:\.\d+)?/]&.delete(",")&.to_f
  end

  def booking_button_icon
    platform_meta[:icon]
  end

  # Uses I18n rather than BOOKING_PLATFORMS[:default_button_name] directly so
  # the public button label follows the site's current locale — the hash's
  # own :label/:default_button_name stay Spanish-only for the Avo admin
  # select field, which always renders in Spanish (config.locale = :es).
  def booking_button_label
    button_name.presence || platform_meta[:default_button_name]
  end

  def gallery_photos
    photos
  end

  private

  def platform_meta
    key = BOOKING_PLATFORMS.key?(booking_platform) ? booking_platform : "custom"
    {
      icon: BOOKING_PLATFORMS.dig(key, :icon),
      label: I18n.t("models.room.booking_platforms.#{key}.label"),
      default_button_name: I18n.t("models.room.booking_platforms.#{key}.default_button_name")
    }
  end
end
