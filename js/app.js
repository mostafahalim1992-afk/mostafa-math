/* Mostafa's Math Hub — theme toggle, the five sample lessons, and the WhatsApp booking form. */
(function () {
  "use strict";

  /* ----- Light / dark theme toggle ----- */
  var themeToggle = document.getElementById("theme-toggle");
  var themeLabel = document.getElementById("theme-toggle-label");
  function syncToggle() {
    var dark = document.documentElement.getAttribute("data-theme") === "dark";
    themeToggle.setAttribute("aria-pressed", dark ? "true" : "false");
    themeToggle.setAttribute("aria-label", dark ? "Switch to light mode" : "Switch to dark mode");
    themeLabel.textContent = dark ? "Light" : "Dark";
  }
  themeToggle.addEventListener("click", function () {
    var next = document.documentElement.getAttribute("data-theme") === "dark" ? "light" : "dark";
    document.documentElement.setAttribute("data-theme", next);
    try { localStorage.setItem("mostafa-math-theme", next); } catch (e) {}
    syncToggle();
  });
  syncToggle();

  /* ----- Sample lessons: tabs ----- */
  var lessonTabs = document.querySelectorAll(".lesson-tab");
  function selectLesson(tab) {
    lessonTabs.forEach(function (t) {
      var selected = t === tab;
      t.setAttribute("aria-selected", selected ? "true" : "false");
      document.getElementById(t.getAttribute("aria-controls")).hidden = !selected;
    });
  }
  lessonTabs.forEach(function (tab, i) {
    tab.addEventListener("click", function () { selectLesson(tab); });
    tab.addEventListener("keydown", function (e) {
      var next = null;
      if (e.key === "ArrowRight") next = lessonTabs[(i + 1) % lessonTabs.length];
      if (e.key === "ArrowLeft") next = lessonTabs[(i - 1 + lessonTabs.length) % lessonTabs.length];
      if (next) { selectLesson(next); next.focus(); }
    });
  });

  /* ----- Sample lessons: quiz + step reveal (per panel) ----- */
  document.querySelectorAll(".lesson-panel").forEach(function (panel) {
    var quizButtons = panel.querySelectorAll(".quiz-opts button");
    var feedback = panel.querySelector(".quiz-feedback");
    var steps = panel.querySelectorAll(".reveal-step");
    var revealBtn = panel.querySelector(".reveal-btn");
    var resetBtn = panel.querySelector(".reset-btn");
    var shown = 0;
    function updateReveal() {
      steps.forEach(function (step, i) { step.hidden = i >= shown; });
      if (shown >= steps.length) {
        revealBtn.hidden = true;
      } else {
        revealBtn.hidden = false;
        revealBtn.textContent = shown === 0 ? "Show me step 1" : "Show step " + (shown + 1) + " of " + steps.length;
      }
      resetBtn.hidden = shown === 0;
    }
    quizButtons.forEach(function (btn) {
      btn.addEventListener("click", function () {
        quizButtons.forEach(function (b) { b.classList.remove("correct", "wrong"); });
        if (btn.getAttribute("data-answer") === "correct") {
          btn.classList.add("correct");
          feedback.textContent = panel.getAttribute("data-correct");
        } else {
          btn.classList.add("wrong");
          feedback.textContent = panel.getAttribute("data-wrong");
        }
      });
    });
    revealBtn.addEventListener("click", function () {
      if (shown < steps.length) { shown += 1; updateReveal(); }
    });
    resetBtn.addEventListener("click", function () {
      shown = 0;
      quizButtons.forEach(function (b) { b.classList.remove("correct", "wrong"); });
      feedback.textContent = "";
      updateReveal();
    });
    updateReveal();
  });

  /* ----- Mobile menu toggle ----- */
  var menuToggle = document.getElementById("menu-toggle");
  var mobileMenu = document.getElementById("mobile-menu");
  if (menuToggle && mobileMenu) {
    function setMenuState(isOpen) {
      mobileMenu.hidden = !isOpen;
      menuToggle.setAttribute("aria-expanded", isOpen ? "true" : "false");
      menuToggle.setAttribute("aria-label", isOpen ? "Close menu" : "Open menu");
      menuToggle.textContent = isOpen ? "✕" : "☰";
    }
    menuToggle.addEventListener("click", function () {
      setMenuState(mobileMenu.hidden);
    });
    mobileMenu.querySelectorAll("a").forEach(function (a) {
      a.addEventListener("click", function () { setMenuState(false); });
    });
  }

  /* ----- Booking form: live WhatsApp message ----- */
  var form = document.getElementById("booking-form");
  var preview = document.getElementById("msg-preview");
  var errorBox = document.getElementById("form-error");
  var copyBtn = document.getElementById("copy-btn");
  var copyBtnDefault = copyBtn.innerHTML;
  var WHATSAPP_NUMBER = "201500091436";

  function fieldValue(id) {
    var el = document.getElementById(id);
    return el ? el.value.trim() : "";
  }
  function lessonType() {
    var checked = form.querySelector('input[name="type"]:checked');
    return checked ? checked.value : "Online";
  }
  function buildMessage() {
    var name = fieldValue("f-name");
    var phone = fieldValue("f-phone");
    var level = fieldValue("f-level");
    var time = fieldValue("f-time");
    var notes = fieldValue("f-notes");
    var lines = ["Hello Mostafa, I would like to book a free trial math lesson."];
    if (name) lines.push("Name: " + name);
    if (phone) lines.push("Phone/WhatsApp: " + phone);
    if (level) lines.push("Student level/year: " + level);
    lines.push("Lesson type: " + lessonType());
    if (time) lines.push("Preferred days/times: " + time);
    if (notes) lines.push("Notes: " + notes);
    return lines.join("\n");
  }
  function clearInvalid() {
    ["f-name", "f-phone", "f-level"].forEach(function (id) {
      var el = document.getElementById(id);
      if (el) el.removeAttribute("aria-invalid");
    });
  }
  function refreshPreview() {
    preview.textContent = buildMessage();
  }
  form.addEventListener("input", function () {
    errorBox.textContent = "";
    clearInvalid();
    refreshPreview();
  });
  form.addEventListener("change", refreshPreview);
  refreshPreview();

  form.addEventListener("submit", function (e) {
    e.preventDefault();
    clearInvalid();
    if (!fieldValue("f-name")) {
      var nameEl = document.getElementById("f-name");
      nameEl.setAttribute("aria-invalid", "true");
      errorBox.textContent = "Please add your name so Mostafa knows who is booking.";
      nameEl.focus();
      return;
    }
    var phoneDigits = fieldValue("f-phone").replace(/\D/g, "");
    if (phoneDigits.length < 8) {
      var phoneEl = document.getElementById("f-phone");
      phoneEl.setAttribute("aria-invalid", "true");
      errorBox.textContent = "Please add a valid WhatsApp or phone number so Mostafa can reach you.";
      phoneEl.focus();
      return;
    }
    if (!fieldValue("f-level")) {
      var levelEl = document.getElementById("f-level");
      levelEl.setAttribute("aria-invalid", "true");
      errorBox.textContent = "Please add the student's level/year so the trial lesson is pitched right.";
      levelEl.focus();
      return;
    }
    errorBox.textContent = "";
    var hp = document.getElementById("f-website");
    if (hp && hp.value.trim()) { return; } // Honeypot spam trap
    var message = buildMessage();

    // Save lead to Supabase (never blocks WhatsApp handoff, but informs user on failure)
    if (window.SUPABASE_CONFIG && window.SUPABASE_CONFIG.url && window.SUPABASE_CONFIG.publishableKey) {
      var payload = {
        name: fieldValue("f-name"),
        phone: fieldValue("f-phone"),
        level: fieldValue("f-level"),
        lesson_type: lessonType() === "At home" ? "home" : "online",
        preferred_times: fieldValue("f-time"),
        notes: fieldValue("f-notes"),
        status: "new"
      };
      fetch(window.SUPABASE_CONFIG.url + "/rest/v1/leads", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "apikey": window.SUPABASE_CONFIG.publishableKey,
          "Authorization": "Bearer " + window.SUPABASE_CONFIG.publishableKey,
          "Prefer": "return=minimal"
        },
        body: JSON.stringify(payload),
        keepalive: true
      }).then(function (r) {
        if (!r.ok) { errorBox.textContent = "Note: online save failed, please make sure to send the WhatsApp message."; }
      }).catch(function () {
        errorBox.textContent = "Note: online save failed, please make sure to send the WhatsApp message.";
      });
    }

    window.open("https://wa.me/" + WHATSAPP_NUMBER + "?text=" + encodeURIComponent(message), "_blank", "noopener");
  });

  copyBtn.addEventListener("click", function () {
    var message = buildMessage();
    function done() {
      copyBtn.textContent = "Copied ✓";
      setTimeout(function () { copyBtn.innerHTML = copyBtnDefault; }, 3500);
    }
    function fallback() {
      var ta = document.createElement("textarea");
      ta.value = message;
      ta.style.position = "fixed";
      ta.style.opacity = "0";
      document.body.appendChild(ta);
      ta.select();
      try { document.execCommand("copy"); done(); }
      catch (err) { errorBox.textContent = "Copying did not work here — please select the message above and copy it manually."; }
      document.body.removeChild(ta);
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(message).then(done, fallback);
    } else {
      fallback();
    }
  });

  /* ----- Lesson option buttons preselect the form ----- */
  document.querySelectorAll("[data-book-type]").forEach(function (btn) {
    btn.addEventListener("click", function () {
      var type = btn.getAttribute("data-book-type");
      var radio = form.querySelector('input[name="type"][value="' + type + '"]');
      if (radio) { radio.checked = true; }
      refreshPreview();
      document.getElementById("book").scrollIntoView({ behavior: "smooth" });
    });
  });
})();
