// Cafe's sales page and thank-you page on mainlab.es. Every sentence is already in the
// HTML, in the page's language; this only decides which one shows.
(function () {
  'use strict';

  // The sales page: the buy form posts to /api/cafe-checkout.php, which redirects to Stripe.
  var form = document.querySelector('[data-cs-buy]');
  if (form) {
    var button = form.querySelector('.cs-submit');
    var label = button.textContent;
    var error = form.querySelector('.cs-error');

    // Back from a checkout that could not be opened.
    if (/[?&]pago=error\b/.test(location.search)) {
      error.hidden = false;
      history.replaceState(null, '', location.pathname + '#comprar');
    }

    form.addEventListener('submit', function () {
      error.hidden = true;
      button.setAttribute('aria-busy', 'true');
      button.textContent = button.getAttribute('data-busy');
    });
    // Coming back with the browser's Back button restores the page as it was left.
    window.addEventListener('pageshow', function () {
      button.removeAttribute('aria-busy');
      button.textContent = label;
    });
  }

  // The thank-you page: ask whether the session in the address is paid, and hand over the download.
  var thanks = document.querySelector('[data-cs-thanks]');
  if (thanks) {
    var show = function (name) {
      thanks.querySelectorAll('.cs-state').forEach(function (state) {
        state.hidden = state.getAttribute('data-state') !== name;
      });
    };

    var session = new URLSearchParams(location.search).get('session_id');
    if (!session) {
      show('none');
      return;
    }

    var tries = 0;
    var ask = function () {
      tries += 1;
      fetch('/api/cafe-order.php?session_id=' + encodeURIComponent(session), { headers: { Accept: 'application/json' } })
        .then(function (response) {
          return response.json().catch(function () {
            return { ok: false, state: 'error' };
          });
        })
        .then(function (order) {
          if (order.ok) {
            thanks.querySelector('[data-download]').href = order.url;
            var emailed = Boolean(order.emailed && order.email);
            thanks.querySelector('[data-email]').textContent = order.email || '';
            thanks.querySelector('[data-emailed]').hidden = !emailed;
            thanks.querySelector('[data-not-emailed]').hidden = emailed;
            show('ok');
            return;
          }
          // Stripe can take a moment to mark the session as paid: ask again a few times.
          if (order.state === 'unpaid' && tries < 8) {
            setTimeout(ask, 2000);
            return;
          }
          show(order.state === 'unpaid' || order.state === 'refunded' ? order.state : order.state === 'unknown' ? 'none' : 'error');
        })
        .catch(function () {
          if (tries < 3) {
            setTimeout(ask, 2000);
            return;
          }
          show('error');
        });
    };
    ask();
  }
})();
