module ApplicationHelper
  # Editable copy managed from Avo > Page contents.
  #
  # Loads every key once per request instead of one query per call site, and
  # treats a blank value as "not set" so clearing a field in Avo falls back to
  # the default rather than rendering an empty heading.
  def page_content(key, default = nil)
    @_page_contents ||= PageContent.includes(:text_translations).index_by(&:key)
    @_page_contents[key.to_s]&.content.presence || default
  end

  STORAGE_MODELS = [
    ActiveStorage::Attachment, ActiveStorage::Blob, ActiveStorage::Attached::One,
    ActiveStorage::VariantWithRecord, ActiveStorage::Variant, ActiveStorage::Preview
  ].freeze

  # Uploads get the same URL in every locale. ApplicationController's
  # default_url_options adds `locale` to every route it builds, and on routes
  # without a locale segment that becomes "?locale=en" — so on /en every
  # photo had a second URL, a second copy in Cloudflare's cache and a second
  # trip to the Pi. An image doesn't change with the language around it.
  def url_for(options = nil)
    return super unless STORAGE_MODELS.any? { |model| options.is_a?(model) }

    rails_storage_proxy_path(options, locale: nil)
  end

  IMAGE_WIDTHS = [ 480, 800, 1200 ].freeze

  # Attributes for an <img> that lets the browser pick its size: a phone
  # downloads the 480px JPEG instead of the 1400px one, a desktop gets the
  # big one. Widths are real (resized by width only, never cropped), so the
  # `w` descriptors are true. Pass `sizes` as the CSS width the image will
  # occupy, e.g. "(min-width: 768px) 33vw, 100vw". `src` is the fallback for
  # anything that ignores srcset, and what scripts reading `img.src` see.
  def responsive_image_attrs(attachment, sizes:, widths: IMAGE_WIDTHS, src_width: nil, quality: 75)
    urls = widths.to_h do |width|
      [ width, url_for(attachment.variant(resize_to_limit: [ width, nil ], format: :jpg, saver: { quality: quality })) ]
    end

    {
      src: urls[src_width || widths[widths.size / 2]],
      srcset: urls.map { |width, url| "#{url} #{width}w" }.join(", "),
      sizes: sizes
    }
  end

  # Rewrites the current path's locale prefix rather than going through
  # `url_for` — "root" and "home/index" both map to home#index, so
  # `url_for(locale: ...)` can't reliably tell which named route to rebuild
  # from and sometimes produces the uglier "/en/home/index" instead of "/en".
  def switch_locale_path(new_locale)
    path = request.path.sub(%r{\A/(en|es)(?=/|\z)}, "")
    path = "" if path == "/"
    path = "/#{new_locale}#{path}" unless new_locale.to_s == I18n.default_locale.to_s
    path = "/" if path.blank?
    request.query_string.presence ? "#{path}?#{request.query_string}" : path
  end

  # Whether the "Easy Edit" WYSIWYG overlay should render on this page.
  # Double-checks admin? on every render (not just at toggle time) so the
  # overlay disappears immediately if the account is ever demoted mid-session.
  def easy_edit_mode?
    session[:easy_edit].present? && current_user&.admin?
  end

  # --- Analytics ---------------------------------------------------------

  def ga4_measurement_id = Rails.configuration.x.ga4_measurement_id

  # GA4 loads only on the real public site (production, answering on the
  # canonical domain — see SeoHelper#canonical_host?), and never for a
  # signed-in staff member, so the team's own browsing and editing doesn't
  # inflate the numbers. Staging, previews and local runs never load it.
  def analytics_enabled?
    ga4_measurement_id.present? && canonical_host? && !user_signed_in?
  end

  # --- Phone lines -------------------------------------------------------
  #
  # The hotel's numbers live in the PhoneNumber table (Avo > Teléfonos): one
  # row can be flagged as the WhatsApp line, another as the line the "Llamar
  # ahora" button dials, and any of them can be listed in the contact
  # section. All three helpers fall back to the legacy `contact_phone`
  # PageContent value when the table is empty, so a site that hasn't had its
  # numbers entered yet renders exactly as it did before.

  DEFAULT_PHONE = "+52 442 212 3456"

  # Every number to list publicly, in admin-defined order. Empty until an
  # admin adds rows — the contact section falls back to `contact_phone`
  # then, so it is never blank.
  def listed_phone_numbers
    @_listed_phone_numbers ||= PhoneNumber.listed.includes(:string_translations).to_a
  end

  # The number WhatsApp links open a chat to.
  def whatsapp_phone
    @_whatsapp_phone ||= PhoneNumber.whatsapp_line&.number.presence || page_content("contact_phone", DEFAULT_PHONE)
  end

  # The number the "Llamar ahora" button dials.
  def call_phone
    @_call_phone ||= PhoneNumber.call_line&.number.presence || page_content("contact_phone", DEFAULT_PHONE)
  end

  # Whether a CTA contact button (:call, :whatsapp, :email) should render.
  # Controlled from the "global" PageContent record in Avo, so an admin can
  # hide a channel they don't want to offer (e.g. phone calls) without losing
  # its configuration — the button markup and its data stay intact either way.
  def cta_button_enabled?(button)
    @_page_contents ||= PageContent.includes(:text_translations).index_by(&:key)
    global = @_page_contents["global"]
    global.nil? || global.public_send("show_cta_#{button}")
  end

  # Active announcements plus any offer flagged for the ticker. Memoized so
  # the layout (which renders the ribbon) and the home nav (which needs to
  # know whether the ribbon is showing, to clear the right amount of space)
  # share one query instead of two.
  def announcement_ticker_items
    @_announcement_ticker_items ||= begin
      active_announcements = Announcement.where(active: true).where("start_date <= ? AND end_date >= ?", Time.current, Time.current)
      items = active_announcements.map { |a| { title: a.title, description: a.description } }
      items + Offer.on_ticker.ordered.includes(:room).map { |o| { title: o.display_title, description: o.ticker_text } }
    end
  end

  # Wraps a page_content value with an Easy Edit pencil trigger when edit
  # mode is on; otherwise renders identically to a plain page_content call,
  # so this is safe to use everywhere page_content already is.
  def editable_content(key, default = nil, tag: :span, raw_html: false, css_class: nil)
    text = page_content(key, default)
    rendered = raw_html ? raw(text) : text
    return rendered unless easy_edit_mode?

    content_tag(tag, rendered, class: class_names("easy-edit-editable", css_class), data: {
      easy_edit_trigger: true,
      easy_edit_resource: "page_content",
      easy_edit_id: key
    })
  end
end
