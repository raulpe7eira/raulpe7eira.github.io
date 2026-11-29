// Unknown address (404.html), loaded in <head> so it runs before anything
// paints: send the visitor to the home page of their language at once,
// passing the address they asked for (?notfound=…) so analytics.js on the home
// page can count it, with consent, and then clean it from the URL.
// <html data-homes> maps each home other than "/" to its language; that
// language goes on <html> so the fallback, shown only if the redirect doesn't
// happen (404.css), is in it. Without JavaScript, the <noscript> meta refresh
// goes to "/" instead.
(function () {
  var root = document.documentElement;
  var homes = JSON.parse(root.dataset.homes || "{}");
  var path = location.pathname;
  var home = Object.keys(homes).find(function (prefix) {
    return path === prefix.slice(0, -1) || path.indexOf(prefix) === 0;
  });
  if (home) root.lang = homes[home];
  // On the fallback, the EN/PT button switches its language in place (its
  // href, the other language's home, is for when this doesn't run)
  document.addEventListener("click", function (event) {
    var button = event.target.closest && event.target.closest(".lang-btn[hreflang]");
    if (!button) return;
    event.preventDefault();
    root.lang = button.getAttribute("hreflang");
  });
  location.replace((home || "/") + "?notfound=" + encodeURIComponent(path + location.search + location.hash));
})();
