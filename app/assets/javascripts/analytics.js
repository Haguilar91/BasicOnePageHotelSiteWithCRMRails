// GA4 conversion events. Only loaded when the GA4 tag is (see
// shared/_google_analytics), so window.gtag is always there when this runs;
// booking_modal.js still guards on window.trackEvent because it loads
// everywhere.
//
//   call_click          a tel: link was tapped
//   whatsapp_click      a WhatsApp link was tapped, or a booking request was
//                       sent through WhatsApp (see booking_modal.js)
//   availability_submit a booking/availability request was sent, by any channel
(function () {
  window.trackEvent = function (name, params) {
    if (typeof window.gtag !== 'function') return;
    window.gtag('event', name, Object.assign({ page_path: window.location.pathname }, params || {}));
  };

  document.addEventListener('click', function (e) {
    const link = e.target.closest && e.target.closest('a[href]');
    if (!link) return;
    const href = link.getAttribute('href') || '';

    if (href.startsWith('tel:')) {
      window.trackEvent('call_click', { link_url: href });
    } else if (/^https?:\/\/(wa\.me|api\.whatsapp\.com|web\.whatsapp\.com|chat\.whatsapp\.com)\b/.test(href)) {
      window.trackEvent('whatsapp_click', { link_url: href });
    }
  });
})();
