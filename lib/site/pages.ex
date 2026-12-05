defmodule Site.Pages do
  @moduledoc "Builds the assigns for each page and renders it inside the layout."

  use Gettext, backend: Site.Gettext

  alias Site.Html
  alias Site.Locale
  alias Site.Resume
  alias Site.ResumeView
  alias Site.Templates

  @sitemap_pages [:home, :resume, :privacy]

  # Pages with their own social card (og:image); the others (privacy) share
  # the home's card in their language, as the 404 has none of its own.
  @card_pages [:home, :resume]

  # Titles are "Subject | Brand" on every page, as on the other sites (static-site
  # standard), so tabs and search results lead with what differs.
  @site_name "Raul Pereira (raulpe7eira)"
  @title_separator " | "

  # The only inline script: applies the saved theme before the first paint.
  # The CSP in `_headers` allows it by its hash (`headers/0`).
  @theme_script ~s|try{var t=localStorage.getItem("theme");if(t)document.documentElement.dataset.theme=t}catch(e){}|

  # Where the site is served. GitHub Pages can't send response headers, so the
  # Content Security Policy goes in a <meta> on every page and no `_headers` is
  # written; Cloudflare Pages reads `_headers` instead (`all/2`).
  @host :github_pages

  # Origins GA4 uses once the visitor accepts the cookies (docs/assets/js/analytics.js)
  @analytics_script "https://www.googletagmanager.com"
  @analytics_hosts "https://*.google-analytics.com https://*.analytics.google.com https://*.googletagmanager.com"

  @doc """
  Returns `{relative_output_path, content}` for every page, in both
  languages, plus `llms.txt` and `404.html`, and `_headers` when the site is
  served by Cloudflare Pages. The sitemap is separate (`sitemap/1`): its dates
  depend on what is already published.

  Options:

    * `:host` - `:github_pages` (the default: the CSP goes in a `<meta>` on
      every page) or `:cloudflare_pages` (the CSP and the other headers go in
      `_headers`)

  Pure: renders in memory and touches no files (apart from reading the
  resume data when none is given), so it can back other front ends (a Mix
  task today, maybe an MCP server later).
  """
  def all(resume \\ Resume.load!(), opts \\ []) do
    host = Keyword.get(opts, :host, @host)

    pages =
      for lang <- Locale.langs(),
          page <- [
            home(lang, host: host),
            resume(lang, resume, host: host),
            privacy(lang, host: host)
          ],
          do: page

    headers = if host == :cloudflare_pages, do: [headers()], else: []

    pages ++ [llms(resume), not_found(host: host)] ++ headers
  end

  @doc """
  `{output_path, html}` of every social card (`og:image`): one per page with
  a card of its own (home and resume) and language. `Site.OgImages` captures
  each HTML into a 1200×630 JPEG at `output_path`, under `docs/`; the English
  home's is `og-image.jpg`, the site's default card.
  """
  def og_cards do
    for page <- @card_pages, lang <- Locale.langs() do
      Locale.with_locale(lang, fn ->
        card = card(lang, page)

        html =
          Templates.og_card(
            lang: Locale.get(lang).lang,
            heading: card.heading,
            line: card.line,
            domain: card.domain
          )

        {card_file(lang, page), html}
      end)
    end
  end

  @doc "`{output_path, url}` of every page listed in the sitemap, in sitemap order."
  def sitemap_pages do
    for page <- @sitemap_pages,
        lang <- Locale.langs(),
        do: {output_file(lang, page), Locale.url(lang, page)}
  end

  @doc """
  Renders `sitemap.xml`. `lastmods` maps each page URL to the date the page
  last changed (`Site.build/2` works it out).
  """
  def sitemap(lastmods) do
    entries =
      for page <- @sitemap_pages, lang <- Locale.langs() do
        url = Locale.url(lang, page)
        %{url: url, lastmod: Map.fetch!(lastmods, url), alternates: alternates(page)}
      end

    {"sitemap.xml", Templates.sitemap(entries: entries)}
  end

  @doc "Renders `llms.txt`, the plain-text summary of the site for LLMs (English only)."
  def llms(resume) do
    text =
      Templates.llms(
        home_en_us: Locale.url(:en_us, :home),
        home_pt_br: Locale.url(:pt_br, :home),
        resume_en_us: Locale.url(:en_us, :resume),
        resume_pt_br: Locale.url(:pt_br, :resume),
        pdf_en_us: Locale.base_url() <> Locale.pdf_path(:en_us),
        pdf_pt_br: Locale.base_url() <> Locale.pdf_path(:pt_br),
        highlights: resume.highlights.en_us
      )

    {"llms.txt", text}
  end

  @doc """
  Renders `.well-known/security.txt` (RFC 9116): where to report a security
  issue in the site. `expires` is the `DateTime` it stops being valid
  (`Site.build/2` works it out).
  """
  def security(expires) do
    path = ".well-known/security.txt"

    text =
      Templates.security(
        contact: "mailto:raul@r3m.tech",
        expires: DateTime.to_iso8601(expires),
        canonical: Locale.base_url() <> "/" <> path
      )

    {path, text}
  end

  @doc """
  Renders `404.html`, which sends unknown addresses to the home page of their
  language at once (`assets/js/404.js`). Its content, a "page not found" in
  every language, shows only if the redirect doesn't happen.
  """
  def not_found(opts \\ []) do
    [default | _others] = Locale.langs()

    # home prefix => language, for every home but "/"
    homes =
      for lang <- Locale.langs(),
          (path = Locale.path(lang, :home)) != "/",
          into: %{},
          do: {path, Locale.get(lang).lang}

    locales =
      for lang <- Locale.langs(), do: Locale.with_locale(lang, fn -> not_found_text(lang) end)

    html =
      Templates.not_found(
        lang: Locale.get(default).lang,
        homes: JSON.encode!(homes),
        title: page_title(Locale.with_locale(default, fn -> gettext("not_found.title") end)),
        theme_script: @theme_script,
        csp_meta: csp_meta(opts),
        locales: locales
      )

    {"404.html", html}
  end

  defp not_found_text(lang) do
    other = Locale.other(lang)

    %{
      lang: Locale.get(lang).lang,
      lang_code: Locale.get(lang).code,
      home_path: Locale.path(lang, :home),
      page_btn_attrs: page_btn_attrs(lang, :not_found),
      page_btn_label: gettext("toolbar.resume"),
      # 404.js switches the language in place; without it, the other language's home
      switch_href: Locale.path(other, :home),
      switch_lang: Locale.get(other).lang,
      switch_label: Locale.with_locale(other, fn -> gettext("toolbar.switch_language") end),
      privacy_btn_attrs: privacy_btn_attrs(lang, :not_found),
      privacy_label: gettext("footer.privacy"),
      avatar_alt: gettext("header.avatar_alt"),
      subtitle: gettext("header.subtitle"),
      oops: gettext("not_found.oops"),
      title: gettext("not_found.title"),
      text: gettext("not_found.text"),
      made_with: gettext("footer.made_with"),
      by: gettext("footer.by"),
      love: gettext("footer.love")
    }
  end

  @doc """
  Renders `_headers`, the response headers Cloudflare Pages sends (GitHub
  Pages ignores the file). The CSP allows only this site, GA4 and the inline
  theme script, by its hash.
  """
  def headers do
    {"_headers", Templates.headers(csp: csp(:header), home_url: Locale.url(:en_us, :home))}
  end

  @doc """
  The Content Security Policy: only this site, GA4 and the inline theme
  script, by its SHA-256. `:header` is the full policy (`_headers`); `:meta`
  leaves out `frame-ancestors`, which browsers ignore in a `<meta>`.
  """
  def csp(delivery) when delivery in [:header, :meta] do
    hash = :sha256 |> :crypto.hash(@theme_script) |> Base.encode64()
    frame_ancestors = if delivery == :header, do: ["frame-ancestors 'none'"], else: []

    Enum.join(
      [
        "default-src 'self'",
        "script-src 'self' 'sha256-#{hash}' #{@analytics_script}",
        "style-src 'self'",
        "font-src 'self'",
        "img-src 'self' #{@analytics_hosts}",
        "connect-src 'self' #{@analytics_hosts}",
        "manifest-src 'self'",
        "object-src 'none'",
        "base-uri 'self'",
        "form-action 'self'"
      ] ++ frame_ancestors ++ ["upgrade-insecure-requests"],
      "; "
    )
  end

  # The CSP as a <meta>, on hosts that can't send it as a header
  defp csp_meta(opts) do
    case Keyword.get(opts, :host, @host) do
      :github_pages ->
        ~s(  <meta http-equiv="Content-Security-Policy" content="#{csp(:meta)}" />\n)

      :cloudflare_pages ->
        ""
    end
  end

  @doc "Renders the home page in `lang` (`:en_us` or `:pt_br`)."
  def home(lang, opts \\ []) do
    Locale.with_locale(lang, fn -> render_home(lang, opts) end)
  end

  @doc "Renders the resume page in `lang` from the resume data."
  def resume(lang, resume, opts \\ []) do
    Locale.with_locale(lang, fn -> render_resume(lang, resume, opts) end)
  end

  @doc "Renders the privacy page in `lang`: what the site collects and the cookie choice."
  def privacy(lang, opts \\ []) do
    Locale.with_locale(lang, fn -> render_privacy(lang, opts) end)
  end

  @doc """
  Renders the HTML that is printed to the resume PDF in `lang`. Returns
  `{relative_pdf_path, html}`; `fonts_dir` is where the Inter WOFF2 files are
  (`docs/assets/fonts/`, the same the site serves; the PDF embeds them).
  """
  def resume_pdf(lang, resume, fonts_dir) do
    Locale.with_locale(lang, fn ->
      view = ResumeView.build(resume, lang)

      html =
        Templates.resume_pdf(
          lang: Locale.get(lang).lang,
          # the same title as the resume page, shown when the PDF opens in a browser tab
          title: page_title(gettext("resume.title")),
          job_title: gettext("profile.job_title"),
          fonts_dir: fonts_dir,
          view: view
        )

      {String.trim_leading(Locale.pdf_path(lang), "/"),
       html |> Html.strip_whitespace_between_tags() |> String.trim()}
    end)
  end

  defp render_home(lang, opts) do
    job_title = gettext("profile.job_title")

    description = gettext("home.description")

    article =
      case lang do
        :en_us -> Templates.home_en_us([])
        :pt_br -> Templates.home_pt_br([])
      end

    jsonld =
      Templates.jsonld_home(
        job_title: job_title,
        description: description,
        base_url: Locale.base_url(),
        home_url: Locale.url(:en_us, :home),
        languages: JSON.encode!(Enum.map(Locale.langs(), &Locale.get(&1).lang))
      )

    assigns =
      Map.merge(base(lang, :home, opts), %{
        title: page_title(job_title),
        description: description,
        og_type: "website",
        extra_head: "",
        jsonld: trim(jsonld),
        content: trim(article) <> "\n\n" <> trim(Templates.social([]))
      })

    {output_file(lang, :home), Templates.layout(assigns)}
  end

  defp render_resume(lang, resume, opts) do
    title = page_title(gettext("resume.title"))
    description = gettext("resume.description")

    jsonld =
      Templates.jsonld_resume(
        url: Locale.url(lang, :resume),
        title: title,
        lang: Locale.get(lang).lang,
        description: description,
        job_title: gettext("profile.job_title"),
        base_url: Locale.base_url(),
        home_url: Locale.url(:en_us, :home)
      )

    section =
      Templates.resume(
        view: ResumeView.build(resume, lang),
        job_title: gettext("profile.job_title"),
        pdf_path: Locale.pdf_path(lang),
        pdf_download_name: Locale.pdf_download_name(lang)
      )

    assigns =
      Map.merge(base(lang, :resume, opts), %{
        title: title,
        description: description,
        og_type: "profile",
        extra_head:
          ~s(  <link rel="stylesheet" href="/assets/css/resume.css" />\n) <>
            ~s(  <script defer src="/assets/js/tooltip.js"></script>\n) <>
            ~s(  <script defer src="/assets/js/recommendations.js"></script>\n) <>
            ~s(  <script defer src="/assets/js/timeline.js"></script>\n),
        jsonld: trim(jsonld),
        content: "    " <> (section |> Html.strip_whitespace_between_tags() |> String.trim())
      })

    {output_file(lang, :resume), Templates.layout(assigns)}
  end

  defp render_privacy(lang, opts) do
    article =
      case lang do
        :en_us -> Templates.privacy_en_us([])
        :pt_br -> Templates.privacy_pt_br([])
      end

    assigns =
      Map.merge(base(lang, :privacy, opts), %{
        title: page_title(gettext("privacy.title")),
        description: gettext("privacy.description"),
        og_type: "website",
        extra_head: "",
        jsonld: "",
        content: trim(article)
      })

    {output_file(lang, :privacy), Templates.layout(assigns)}
  end

  defp page_title(subject), do: subject <> @title_separator <> @site_name

  # The site name in the header is the home's <h1>; the other pages have an
  # <h1> of their own (the resume's name, the privacy title), so it is a <p>
  # there, styled the same (.site-name)
  defp site_name_html(:home), do: ~s(<h1 class="site-name">raulpe7eira</h1>)
  defp site_name_html(_page), do: ~s(<p class="site-name">raulpe7eira</p>)

  # What a page's social card says (in the current Gettext locale); the alt
  # text describes it
  defp card(lang, :home) do
    job_title = gettext("profile.job_title")

    %{
      heading: "raulpe7eira",
      line: job_title,
      domain: domain(lang, :home),
      alt: @site_name <> " - " <> job_title
    }
  end

  defp card(lang, :resume) do
    heading = gettext("resume.title")
    line = gettext("profile.job_title")

    %{
      heading: heading,
      line: line,
      domain: domain(lang, :resume),
      alt: heading <> " - " <> @site_name <> " - " <> line
    }
  end

  defp card(lang, _page), do: card(lang, :home)

  # the address as the card shows it, e.g. "raulpe7eira.tech/pt/resume"
  defp domain(lang, page),
    do: "raulpe7eira.tech" <> String.trim_trailing(Locale.path(lang, page), "/")

  defp card_page(page) when page in @card_pages, do: page
  defp card_page(_page), do: :home

  # the English home's card keeps the standard name (og-image.jpg, the site's
  # default card); the others add the page and the language
  defp card_file(:en_us, :home), do: "assets/images/og-image.jpg"
  defp card_file(lang, :home), do: "assets/images/og-image-#{locale_suffix(lang)}.jpg"
  defp card_file(lang, page), do: "assets/images/og-image-#{page}-#{locale_suffix(lang)}.jpg"

  defp locale_suffix(lang), do: String.downcase(Locale.get(lang).lang)

  defp base(lang, page, opts) do
    locale = Locale.get(lang)
    other = Locale.other(lang)
    other_locale = Locale.get(other)

    %{
      lang: locale.lang,
      base_url: Locale.base_url(),
      lang_key: String.downcase(locale.lang),
      lang_code: locale.code,
      job_title: gettext("profile.job_title"),
      theme_script: @theme_script,
      csp_meta: csp_meta(opts),
      url: Locale.url(lang, page),
      url_en_us: Locale.url(:en_us, page),
      url_pt_br: Locale.url(:pt_br, page),
      og_locale: locale.og_locale,
      og_locale_alternate: other_locale.og_locale,
      og_image: Locale.base_url() <> "/" <> card_file(lang, card_page(page)),
      og_image_alt: card(lang, page).alt,
      page_btn_attrs: page_btn_attrs(lang, page),
      page_btn_label: gettext("toolbar.resume"),
      switch_href: Locale.path(other, page),
      switch_lang: other_locale.lang,
      # the switch is labeled in the language it switches to
      switch_label: Locale.with_locale(other, fn -> gettext("toolbar.switch_language") end),
      home_path: Locale.path(lang, :home),
      avatar_alt: gettext("header.avatar_alt"),
      site_name_html: site_name_html(page),
      subtitle: gettext("header.subtitle"),
      made_with: gettext("footer.made_with"),
      by: gettext("footer.by"),
      # read aloud in place of the heart, which screen readers skip
      love: gettext("footer.love"),
      privacy_path: Locale.path(lang, :privacy),
      privacy_btn_attrs: privacy_btn_attrs(lang, page),
      privacy_label: gettext("footer.privacy"),
      consent_text: gettext("consent.text"),
      consent_accept: gettext("consent.accept"),
      consent_decline: gettext("consent.decline")
    }
  end

  # The toolbar switch is on on the resume and links back home;
  # on the other pages it is off and links to the resume.
  defp page_btn_attrs(lang, :resume),
    do:
      ~s(class="page-btn on" href="#{Locale.path(lang, :home)}" role="switch" aria-checked="true" aria-current="page")

  defp page_btn_attrs(lang, _page),
    do:
      ~s(class="page-btn" href="#{Locale.path(lang, :resume)}" role="switch" aria-checked="false")

  # The shield in the toolbar is a toggle like the resume switch: on the
  # privacy page it is on and links back home; elsewhere it links to it.
  defp privacy_btn_attrs(lang, :privacy),
    do:
      ~s(class="privacy-btn on" href="#{Locale.path(lang, :home)}" role="switch" aria-checked="true" aria-current="page")

  defp privacy_btn_attrs(lang, _page),
    do:
      ~s(class="privacy-btn" href="#{Locale.path(lang, :privacy)}" role="switch" aria-checked="false")

  # every locale, plus x-default pointing to the default (first) one
  defp alternates(page) do
    [default | _others] = Locale.langs()
    links = for lang <- Locale.langs(), do: {Locale.get(lang).lang, Locale.url(lang, page)}
    links ++ [{"x-default", Locale.url(default, page)}]
  end

  defp output_file(lang, page), do: Path.join(page_dir(lang, page), "index.html")

  defp page_dir(lang, page), do: String.trim_leading(Locale.path(lang, page), "/")

  defp trim(html), do: String.trim_trailing(html, "\n")
end
