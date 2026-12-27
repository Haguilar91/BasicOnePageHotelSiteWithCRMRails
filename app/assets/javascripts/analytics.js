// The site's three conversions, sent to GA4. Mark each one as a "key event"
// in GA4 (Admin > Events) for it to count as a conversion:
//
//   whatsapp_click       a WhatsApp button or link was pressed
//   call_click           a phone link was pressed
//   availability_submit  the availability form was completed and sent
//                        (`method` says whether by whatsapp or email)
//
// Never send what the guest typed (name, dates, phone): GA4 forbids
// personal data. Only loaded when a measurement ID is configured.
(function () {
  function track(name, params) {
    if (typeof window.gtag !== 'function') return;
    window.gtag('event', name, Object.assign({ page_language: document.documentElement.lang }, params));
  }

  // One listener on the document, so links added later are covered too.
  document.addEventListener('click', function (event) {
    const target = event.target.closest('a[href], [data-book-channel="whatsapp"]');
    if (!target) return;

    const href = target.getAttribute('href') || '';
    if (href.startsWith('tel:')) {
      track('call_click');
    } else if (target.dataset.bookChannel === 'whatsapp' || /\/\/(wa\.me|(api|web)\.whatsapp\.com)\//.test(href)) {
      track('whatsapp_click');
    }
  });

  document.addEventListener('booking:submitted', function (event) {
    track('availability_submit', { method: event.detail.channel });
  });
})();
