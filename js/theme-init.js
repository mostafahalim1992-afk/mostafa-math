/* Runs before the page paints, so the visitor's saved theme (or their device setting) applies with no flash. Keep this in <head>. */
(function () {
    var theme = null;
    try { theme = localStorage.getItem("mostafa-math-theme"); } catch (e) {}
    if (theme !== "light" && theme !== "dark") {
      theme = window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
    }
    document.documentElement.setAttribute("data-theme", theme);
  })();
