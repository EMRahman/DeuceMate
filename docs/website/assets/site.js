/* DeuceMate marketing site — tiny vanilla JS, no dependencies.
   1) sticky-nav shadow on scroll
   2) mobile nav toggle
   3) mobile share-QR modal (degrades to opening assets/deucemate-qr.svg directly)
   4) reveal-on-scroll via IntersectionObserver
   Degrades gracefully: with JS off, nav links stay visible and all
   .reveal content is shown (see the <noscript> rule in the <head>). */
(function () {
  "use strict";

  var nav = document.querySelector(".nav");
  var toggle = document.querySelector(".nav-toggle");

  function closeMenu() {
    if (!nav || !toggle) return;
    nav.classList.remove("open");
    toggle.setAttribute("aria-expanded", "false");
  }

  /* 1) Add a frosted background to the nav once the page scrolls. */
  function onScroll() {
    nav.classList.toggle("scrolled", window.scrollY > 12);
  }
  if (nav) {
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();
  }

  /* 2) Mobile menu toggle. */
  if (toggle && nav) {
    toggle.addEventListener("click", function () {
      var open = nav.classList.toggle("open");
      toggle.setAttribute("aria-expanded", open ? "true" : "false");
    });
    // Close the menu after tapping a link.
    nav.querySelectorAll(".nav-links a").forEach(function (a) {
      a.addEventListener("click", closeMenu);
    });
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape" && nav.classList.contains("open")) {
        closeMenu();
        toggle.focus();
      }
    });
  }

  /* 3) Mobile share-QR modal. */
  var SITE_URL = "https://emrahman.github.io/DeuceMate/";
  var qrTriggers = document.querySelectorAll("[data-qr-open]");
  if (qrTriggers.length) {
    var overlay = null;
    var closeBtn = null;
    var copyBtn = null;
    var doneBtn = null;
    var qrImg = null;
    var copyTimer = null;
    var returnFocusEl = null;
    var modalActive = false;

    function isQrModalOpen() {
      return !!(overlay && (overlay.open || overlay.hasAttribute("open")));
    }

    function fallbackCopy(text) {
      var ta = null;
      try {
        var host = (overlay && isQrModalOpen()) ? overlay : document.body;
        ta = document.createElement("textarea");
        ta.value = text;
        ta.setAttribute("readonly", "");
        ta.style.position = "fixed";
        ta.style.top = "-1000px";
        ta.style.opacity = "0";
        host.appendChild(ta);
        ta.focus({ preventScroll: true });
        ta.select();
        ta.setSelectionRange(0, text.length);
        return typeof document.execCommand === "function" && document.execCommand("copy");
      } catch (e) {
        return false;
      } finally {
        if (ta && ta.parentNode) ta.parentNode.removeChild(ta);
        if (copyBtn && isQrModalOpen()) copyBtn.focus({ preventScroll: true });
      }
    }

    function flashCopied() {
      if (!copyBtn || !isQrModalOpen()) return;
      clearTimeout(copyTimer);
      copyBtn.textContent = "Copied!";
      copyTimer = setTimeout(function () {
        if (copyBtn) copyBtn.textContent = "Copy link";
      }, 2000);
    }

    function copySiteUrl() {
      if (navigator.clipboard && typeof navigator.clipboard.writeText === "function") {
        navigator.clipboard.writeText(SITE_URL).then(flashCopied, function () {
          if (isQrModalOpen() && fallbackCopy(SITE_URL)) flashCopied();
        });
        return;
      }
      if (fallbackCopy(SITE_URL)) flashCopied();
    }

    function trapFocus(event) {
      var focusables = [closeBtn, copyBtn, doneBtn];
      var idx = focusables.indexOf(document.activeElement);
      if (event.shiftKey) {
        if (idx <= 0) {
          event.preventDefault();
          focusables[focusables.length - 1].focus();
        }
      } else if (idx === -1 || idx >= focusables.length - 1) {
        event.preventDefault();
        focusables[0].focus();
      }
    }

    function onDocumentKeydown(event) {
      if (!isQrModalOpen()) return;
      if (overlay.contains(event.target)) return;
      event.stopPropagation();
      event.stopImmediatePropagation();
      if (event.key === "Escape") {
        event.preventDefault();
        closeQrModal();
      } else if (event.key === "Tab") {
        event.preventDefault();
        closeBtn.focus();
      } else {
        event.preventDefault();
      }
    }

    function finishCloseQrModal() {
      if (!modalActive) return;
      modalActive = false;
      document.body.classList.remove("qr-open");
      document.removeEventListener("keydown", onDocumentKeydown, true);
      clearTimeout(copyTimer);
      if (copyBtn) copyBtn.textContent = "Copy link";
      var target = returnFocusEl;
      returnFocusEl = null;
      if (target && typeof target.focus === "function") {
        target.focus();
      }
    }

    function closeQrModal() {
      if (!isQrModalOpen() && !modalActive) return;
      if (typeof overlay.close === "function" && overlay.open) {
        overlay.close();
      } else {
        overlay.removeAttribute("open");
      }
      finishCloseQrModal();
    }

    function ensureQrModal(imgSrc) {
      if (overlay) {
        if (imgSrc && qrImg.getAttribute("src") !== imgSrc) qrImg.setAttribute("src", imgSrc);
        return;
      }
      overlay = document.createElement("dialog");
      overlay.className = "qr-overlay";
      overlay.setAttribute("aria-labelledby", "qr-modal-title");
      overlay.setAttribute("aria-describedby", "qr-modal-sub");

      var card = document.createElement("div");
      card.className = "qr-card";

      closeBtn = document.createElement("button");
      closeBtn.type = "button";
      closeBtn.className = "qr-close";
      closeBtn.setAttribute("aria-label", "Close QR code");
      closeBtn.innerHTML = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><line x1="6" y1="6" x2="18" y2="18"/><line x1="18" y1="6" x2="6" y2="18"/></svg>';
      closeBtn.addEventListener("click", closeQrModal);

      var title = document.createElement("h2");
      title.className = "qr-title";
      title.id = "qr-modal-title";
      title.textContent = "Share DeuceMate";

      var sub = document.createElement("p");
      sub.className = "qr-sub";
      sub.id = "qr-modal-sub";
      sub.textContent = "Scan to open the website.";

      var frame = document.createElement("div");
      frame.className = "qr-frame";

      qrImg = document.createElement("img");
      qrImg.className = "qr-img";
      qrImg.src = imgSrc || "assets/deucemate-qr.svg";
      qrImg.alt = "QR code for " + SITE_URL;
      qrImg.width = 248;
      qrImg.height = 248;
      frame.appendChild(qrImg);

      var urlText = document.createElement("p");
      urlText.className = "qr-url";
      urlText.textContent = "emrahman.github.io/DeuceMate";

      var actions = document.createElement("div");
      actions.className = "qr-actions";

      copyBtn = document.createElement("button");
      copyBtn.type = "button";
      copyBtn.className = "btn btn-ghost";
      copyBtn.setAttribute("aria-live", "polite");
      copyBtn.textContent = "Copy link";
      copyBtn.addEventListener("click", copySiteUrl);

      doneBtn = document.createElement("button");
      doneBtn.type = "button";
      doneBtn.className = "btn btn-primary";
      doneBtn.textContent = "Done";
      doneBtn.addEventListener("click", closeQrModal);

      actions.appendChild(copyBtn);
      actions.appendChild(doneBtn);

      card.appendChild(closeBtn);
      card.appendChild(title);
      card.appendChild(sub);
      card.appendChild(frame);
      card.appendChild(urlText);
      card.appendChild(actions);
      overlay.appendChild(card);

      overlay.addEventListener("click", function (event) {
        if (event.target === overlay) closeQrModal();
      });
      overlay.addEventListener("keydown", function (event) {
        if (!isQrModalOpen()) return;
        // Keep keys inside the dialog from triggering page-level demo shortcuts.
        event.stopPropagation();
        if (event.key === "Escape") {
          event.preventDefault();
          closeQrModal();
          return;
        }
        if (event.key === "Tab") {
          trapFocus(event);
        }
      });
      overlay.addEventListener("cancel", function (event) {
        event.preventDefault();
        closeQrModal();
      });
      overlay.addEventListener("close", finishCloseQrModal);

      document.body.appendChild(overlay);
    }

    function openQrModal(trigger) {
      var fromNavMenu = !!(nav && nav.contains(trigger) && toggle);
      returnFocusEl = fromNavMenu ? toggle : trigger;
      closeMenu();
      ensureQrModal(trigger.getAttribute("href"));
      if (!isQrModalOpen()) {
        if (typeof overlay.showModal === "function") {
          overlay.classList.remove("qr-fallback");
          overlay.showModal();
        } else {
          overlay.classList.add("qr-fallback");
          overlay.setAttribute("open", "");
        }
      }
      modalActive = true;
      document.body.classList.add("qr-open");
      document.addEventListener("keydown", onDocumentKeydown, true);
      closeBtn.focus();
    }

    qrTriggers.forEach(function (trigger) {
      trigger.setAttribute("role", "button");
      trigger.setAttribute("aria-haspopup", "dialog");
      trigger.addEventListener("click", function (event) {
        if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
        event.preventDefault();
        openQrModal(trigger);
      });
      trigger.addEventListener("keydown", function (event) {
        if (event.key === " ") {
          event.preventDefault();
          openQrModal(trigger);
        }
      });
    });
  }

  /* 4) Reveal elements as they enter the viewport. */
  var reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  var items = document.querySelectorAll(".reveal");

  if (reduced || !("IntersectionObserver" in window)) {
    items.forEach(function (el) { el.classList.add("in"); });
  } else {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add("in");
          io.unobserve(entry.target);
        }
      });
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.12 });

    items.forEach(function (el) { io.observe(el); });
  }
})();
