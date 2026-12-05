defmodule Site.PagesTest do
  use ExUnit.Case, async: true

  alias Site.Pages
  alias Site.Resume

  setup_all do
    %{resume: Resume.load!()}
  end

  describe "home/2" do
    test "puts the CSP right after the charset, before any script" do
      [head, _rest] = String.split(home(:en_us), "<script", parts: 2)

      assert head =~
               ~s(<meta charset="UTF-8" />\n  <meta http-equiv="Content-Security-Policy" content="#{Pages.csp(:meta)}" />)
    end

    test "lets search engines index it with large image previews" do
      assert home(:en_us) =~
               ~s(<meta name="robots" content="index,follow,max-image-preview:large" />)
    end

    test "writes the English page to index.html" do
      assert {"index.html", _html} = Pages.home(:en_us)
    end

    test "writes the Portuguese page to pt/index.html" do
      assert {"pt/index.html", _html} = Pages.home(:pt_br)
    end

    test "sets lang=en-US on the English page" do
      assert home(:en_us) =~ ~s(<html lang="en-US">)
    end

    test "sets lang=pt-BR on the Portuguese page" do
      assert home(:pt_br) =~ ~s(<html lang="pt-BR">)
    end

    test "has the English title" do
      assert home(:en_us) =~ "<title>Software Engineer | Raul Pereira (raulpe7eira)</title>"
    end

    test "has the Portuguese title" do
      assert home(:pt_br) =~ "<title>Engenheiro de Software | Raul Pereira (raulpe7eira)</title>"
    end

    test "has the English description" do
      assert home(:en_us) =~
               ~s(<meta name="description" content="Software engineer with 20+ years)
    end

    test "has the Portuguese description" do
      assert home(:pt_br) =~ ~s(<meta name="description" content="Engenheiro de software)
    end

    test "English canonical points to itself" do
      assert home(:en_us) =~ ~s(<link rel="canonical" href="https://www.raulpe7eira.tech/" />)
    end

    test "Portuguese canonical points to itself" do
      assert home(:pt_br) =~ ~s(<link rel="canonical" href="https://www.raulpe7eira.tech/pt/" />)
    end

    test "hreflang en-US points to the English page" do
      assert home(:pt_br) =~ ~s(hreflang="en-US" href="https://www.raulpe7eira.tech/")
    end

    test "hreflang pt-BR points to the Portuguese page" do
      assert home(:en_us) =~ ~s(hreflang="pt-BR" href="https://www.raulpe7eira.tech/pt/")
    end

    test "makes the site name in the header its h1" do
      assert home(:en_us) =~ ~s(<h1 class="site-name">raulpe7eira</h1>)
    end

    test "hreflang x-default points to the English page" do
      assert home(:pt_br) =~ ~s(hreflang="x-default" href="https://www.raulpe7eira.tech/")
    end

    test "points the social preview image to the canonical host" do
      assert home(:en_us) =~
               ~s(<meta property="og:image" content="https://www.raulpe7eira.tech/assets/images/og-image.jpg" />)
    end

    test "Portuguese home has its own social card" do
      assert home(:pt_br) =~
               ~s(<meta name="twitter:image" content="https://www.raulpe7eira.tech/assets/images/og-image-pt-br.jpg" />)
    end

    test "describes the card in the image alt" do
      assert home(:pt_br) =~
               ~s|<meta property="og:image:alt" content="Raul Pereira (raulpe7eira) - Engenheiro de Software" />|
    end

    test "English language switch is named by its visible code, then where it goes" do
      assert home(:en_us) =~ ~s(aria-label="EN, Ver em português" title="Ver em português">EN</a>)
    end

    test "Portuguese language switch is named by its visible code, then where it goes" do
      assert home(:pt_br) =~ ~s(aria-label="PT, View in English" title="View in English">PT</a>)
    end

    test "English footer link reads the heart as love" do
      assert home(:en_us) =~
               ~s(Made with <span class="heart" aria-hidden="true">&hearts;</span><span class="sr-only">love</span> by)
    end

    test "Portuguese footer link reads the heart as love" do
      assert home(:pt_br) =~
               ~s(Feito com <span class="heart" aria-hidden="true">&hearts;</span><span class="sr-only">amor</span> por)
    end

    test "footer link is named by its own text, with no aria-label" do
      refute home(:en_us) =~ ~r{<a href="https://www.r3m.tech/"[^>]*aria-label}
    end

    test "footer writes Tech, shown in capitals by CSS, so it is read as a word" do
      assert home(:en_us) =~ ~s(<span class="tech">Tech</span>)
    end

    test "English language switch links to the Portuguese page" do
      assert home(:en_us) =~ ~s(<a class="lang-btn" href="/pt/" hreflang="pt-BR")
    end

    test "Portuguese language switch links to the English page" do
      assert home(:pt_br) =~ ~s(<a class="lang-btn" href="/" hreflang="en-US")
    end

    test "English resume switch is off and links to /resume/" do
      assert home(:en_us) =~
               ~s(<a class="page-btn" href="/resume/" role="switch" aria-checked="false">)
    end

    test "Portuguese resume switch is off and links to /pt/resume/" do
      assert home(:pt_br) =~
               ~s(<a class="page-btn" href="/pt/resume/" role="switch" aria-checked="false">)
    end

    test "English JSON-LD has a Person with the English job title" do
      assert %{"jobTitle" => "Software Engineer"} = jsonld_node(home(:en_us), "Person")
    end

    test "Portuguese JSON-LD has a Person with the Portuguese job title" do
      assert %{"jobTitle" => "Engenheiro de Software"} = jsonld_node(home(:pt_br), "Person")
    end

    test "JSON-LD identifies the Person by the home URL" do
      assert %{"@id" => "https://www.raulpe7eira.tech/#person"} =
               jsonld_node(home(:en_us), "Person")
    end

    test "JSON-LD has a WebSite in both languages, published by the Person" do
      assert %{
               "@id" => "https://www.raulpe7eira.tech/#website",
               "inLanguage" => ["en-US", "pt-BR"],
               "publisher" => %{"@id" => "https://www.raulpe7eira.tech/#person"}
             } = jsonld_node(home(:en_us), "WebSite")
    end

    test "applies the saved theme with the inline script before the first paint" do
      assert home(:en_us) =~ ~s{<script>try{var t=localStorage.getItem("theme");}
    end

    test "English page uses only icons defined in the sprite" do
      assert icon_refs(home(:en_us)) -- sprite_ids() == []
    end

    test "Portuguese page uses only icons defined in the sprite" do
      assert icon_refs(home(:pt_br)) -- sprite_ids() == []
    end

    test "leaves no template tags in the English page" do
      refute home(:en_us) =~ "<%"
    end

    test "leaves no template tags in the Portuguese page" do
      refute home(:pt_br) =~ "<%"
    end

    test "English toolbar shield links to the English privacy page" do
      assert home(:en_us) =~
               ~s(<a class="privacy-btn" href="/privacy/" role="switch" aria-checked="false" aria-label="Privacy")
    end

    test "Portuguese toolbar shield links to the Portuguese privacy page" do
      assert home(:pt_br) =~
               ~s(<a class="privacy-btn" href="/pt/privacy/" role="switch" aria-checked="false")
    end

    test "starts with the consent banner hidden" do
      assert home(:en_us) =~
               ~s(<div id="consent" class="consent" role="region" aria-labelledby="consent-text-en-us" hidden>)
    end

    test "English banner offers Accept and Decline" do
      assert home(:en_us) =~
               ~r{data-consent="granted">Accept</button>\s*<button type="button" data-consent="denied">Decline</button>}
    end

    test "Portuguese banner offers Aceitar and Recusar" do
      assert home(:pt_br) =~
               ~r{data-consent="granted">Aceitar</button>\s*<button type="button" data-consent="denied">Recusar</button>}
    end
  end

  describe "privacy/2" do
    test "writes the English page to privacy/index.html" do
      assert {"privacy/index.html", _html} = Pages.privacy(:en_us)
    end

    test "writes the Portuguese page to pt/privacy/index.html" do
      assert {"pt/privacy/index.html", _html} = Pages.privacy(:pt_br)
    end

    test "leads with its own h1, the page title" do
      assert privacy(:pt_br) =~ "<h1>Privacidade</h1>"
    end

    test "keeps the site name in the header out of the headings" do
      assert privacy(:en_us) =~ ~s(<p class="site-name">raulpe7eira</p>)
    end

    test "shares the home's social card in its language" do
      assert privacy(:pt_br) =~
               ~s(<meta property="og:image" content="https://www.raulpe7eira.tech/assets/images/og-image-pt-br.jpg" />)
    end

    test "describes the home's card in the image alt" do
      assert privacy(:en_us) =~
               ~s|<meta property="og:image:alt" content="Raul Pereira (raulpe7eira) - Software Engineer" />|
    end

    test "has the English title" do
      assert privacy(:en_us) =~ "<title>Privacy | Raul Pereira (raulpe7eira)</title>"
    end

    test "has the Portuguese title" do
      assert privacy(:pt_br) =~ "<title>Privacidade | Raul Pereira (raulpe7eira)</title>"
    end

    test "English canonical points to itself" do
      assert privacy(:en_us) =~
               ~s(<link rel="canonical" href="https://www.raulpe7eira.tech/privacy/" />)
    end

    test "English language switch links to the Portuguese privacy page" do
      assert privacy(:en_us) =~ ~s(class="lang-btn" href="/pt/privacy/")
    end

    test "Portuguese language switch links to the English privacy page" do
      assert privacy(:pt_br) =~ ~s(class="lang-btn" href="/privacy/")
    end

    test "English resume switch is off and links to /resume/" do
      assert privacy(:en_us) =~
               ~s(class="page-btn" href="/resume/" role="switch" aria-checked="false")
    end

    test "English shield is on and links back home" do
      assert privacy(:en_us) =~
               ~s(class="privacy-btn on" href="/" role="switch" aria-checked="true" aria-current="page")
    end

    test "Portuguese shield is on and links back home" do
      assert privacy(:pt_br) =~
               ~s(class="privacy-btn on" href="/pt/" role="switch" aria-checked="true" aria-current="page")
    end

    test "has the button that changes the cookie choice" do
      assert privacy(:en_us) =~ "data-consent-reset>Change cookie preferences</button>"
    end

    test "names the data subject rights of art. 18 of the LGPD" do
      assert privacy(:en_us) =~ "through the contact below (LGPD, art. 18)"
    end

    test "says how long Google keeps the analytics data" do
      assert privacy(:pt_br) =~ "guarda esses dados por 14 meses"
    end

    test "gives the R3M Tech email as contact" do
      assert privacy(:pt_br) =~ ~s(<a href="mailto:raul@r3m.tech")
    end

    test "English page uses only icons defined in the sprite" do
      assert icon_refs(privacy(:en_us)) -- sprite_ids() == []
    end

    test "leaves no template tags in the English page" do
      refute privacy(:en_us) =~ "<%"
    end

    test "leaves no template tags in the Portuguese page" do
      refute privacy(:pt_br) =~ "<%"
    end
  end

  describe "resume/3" do
    test "writes the English resume to resume/index.html", %{resume: resume} do
      assert {"resume/index.html", _html} = Pages.resume(:en_us, resume)
    end

    test "writes the Portuguese resume to pt/resume/index.html", %{resume: resume} do
      assert {"pt/resume/index.html", _html} = Pages.resume(:pt_br, resume)
    end

    test "has the English title", %{resume: resume} do
      assert resume(:en_us, resume) =~ "<title>Resume | Raul Pereira (raulpe7eira)</title>"
    end

    test "has the Portuguese title", %{resume: resume} do
      assert resume(:pt_br, resume) =~ "<title>Currículo | Raul Pereira (raulpe7eira)</title>"
    end

    test "has the name as its only h1", %{resume: resume} do
      html = resume(:en_us, resume)

      assert html =~ "<h1>Raul Pereira da Silva</h1>"
      assert length(Regex.scan(~r/<h1[ >]/, html)) == 1
    end

    test "has its own social card", %{resume: resume} do
      assert resume(:pt_br, resume) =~
               ~s(<meta property="og:image" content="https://www.raulpe7eira.tech/assets/images/og-image-resume-pt-br.jpg" />)
    end

    test "describes its card in the image alt", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s|<meta name="twitter:image:alt" content="Resume - Raul Pereira (raulpe7eira) - Software Engineer" />|
    end

    test "lists the recommendations under an anchor", %{resume: resume} do
      assert resume(:en_us, resume) =~ ~s(<h2 id="recommendations">Recommendations</h2>)
    end

    test "keeps the recommendations in English on the Portuguese page", %{resume: resume} do
      assert resume(:pt_br, resume) =~
               ~s(<blockquote lang="en"><p>I really enjoyed working with Raul.)
    end

    test "shows each recommendation's highlight in large type", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<p class="pull" lang="en">Raul is that kind of professional that pushes the whole team forward.<span class="om">…</span></p>)
    end

    test "keeps the full recommendation behind read in full", %{resume: resume} do
      assert resume(:pt_br, resume) =~
               ~s(<details name="recommendations"><summary><span class="rd-more">Ler completa</span><span class="rd-less">Mostrar menos</span></summary><blockquote lang="en">)
    end

    test "opens one recommendation at a time", %{resume: resume} do
      assert resume(:en_us, resume) =~ ~s(<details name="recommendations">)
      refute resume(:en_us, resume) =~ ~s(<details>)
    end

    test "links each recommendation to its author's profile", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<a class="who" href="https://www.linkedin.com/in/valeriia-maliarenko-941842bb")
    end

    test "shows the recommender's headline on hover", %{resume: resume} do
      assert resume(:en_us, resume) =~ ~s(title="Middle Business Analyst at DataArt")
    end

    test "shows the recommender's photo", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<img class="av" src="/assets/images/people/farrell-dalsing.jpg" alt="" loading="lazy">)
    end

    test "links to all recommendations on LinkedIn", %{resume: resume} do
      assert resume(:pt_br, resume) =~
               ~s(<a href="https://linkedin.com/in/raulpe7eira/details/recommendations/">Todas as recomendações no LinkedIn</a>)
    end

    test "leaves hidden recommendations out", %{resume: resume} do
      refute resume(:en_us, resume) =~ "Magdalena Sgavetti"
    end

    test "English canonical points to itself", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<link rel="canonical" href="https://www.raulpe7eira.tech/resume/" />)
    end

    test "Portuguese canonical points to itself", %{resume: resume} do
      assert resume(:pt_br, resume) =~
               ~s(<link rel="canonical" href="https://www.raulpe7eira.tech/pt/resume/" />)
    end

    test "English language switch links to the Portuguese resume", %{resume: resume} do
      assert resume(:en_us, resume) =~ ~s(<a class="lang-btn" href="/pt/resume/" hreflang="pt-BR")
    end

    test "English resume switch is on and links back home", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<a class="page-btn on" href="/" role="switch" aria-checked="true" aria-current="page">)
    end

    test "Portuguese resume switch is on and links back home", %{resume: resume} do
      assert resume(:pt_br, resume) =~
               ~s(<a class="page-btn on" href="/pt/" role="switch" aria-checked="true" aria-current="page">)
    end

    test "loads no fonts from Google", %{resume: resume} do
      refute resume(:en_us, resume) =~ "fonts.googleapis.com"
    end

    test "preloads the self-hosted font", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<link rel="preload" href="/assets/fonts/inter-regular.woff2")
    end

    test "loads the resume styles", %{resume: resume} do
      assert resume(:en_us, resume) =~ ~s(<link rel="stylesheet" href="/assets/css/resume.css" />)
    end

    test "English JSON-LD is a ProfilePage in English", %{resume: resume} do
      assert %{"@type" => "ProfilePage", "inLanguage" => "en-US"} = jsonld(resume(:en_us, resume))
    end

    test "JSON-LD Person is the same as on the home page", %{resume: resume} do
      assert %{"mainEntity" => %{"@id" => "https://www.raulpe7eira.tech/#person"}} =
               jsonld(resume(:en_us, resume))
    end

    test "JSON-LD ProfilePage is part of the WebSite", %{resume: resume} do
      assert %{"isPartOf" => %{"@id" => "https://www.raulpe7eira.tech/#website"}} =
               jsonld(resume(:en_us, resume))
    end

    test "Portuguese JSON-LD is a ProfilePage in Portuguese", %{resume: resume} do
      assert %{"@type" => "ProfilePage", "inLanguage" => "pt-BR"} = jsonld(resume(:pt_br, resume))
    end

    test "English page links the English PDF", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(href="/downloads/raul-pereira-da-silva-resume-en-us.pdf" download="raul-pereira-da-silva-resume.pdf")
    end

    test "Portuguese page links the Portuguese PDF", %{resume: resume} do
      assert resume(:pt_br, resume) =~
               ~s(href="/downloads/raul-pereira-da-silva-resume-pt-br.pdf" download="raul-pereira-da-silva-curriculo.pdf")
    end

    test "has the English section titles", %{resume: resume} do
      assert resume(:en_us, resume) =~ "<h2>Experience</h2>"
    end

    test "has the Portuguese section titles", %{resume: resume} do
      assert resume(:pt_br, resume) =~ "<h2>Experiência</h2>"
    end

    test "escapes text from the data", %{resume: resume} do
      assert resume(:en_us, resume) =~ "Amex&#x27;s travel platform"
    end

    test "marks companies that were acquired", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<span class="acq" role="img" aria-label="acquired by Evertec" data-tip="acquired by Evertec">acquired</span>)
    end

    test "marks schools that closed", %{resume: resume} do
      assert resume(:pt_br, resume) =~ ~s(data-tip="Encerrado em 2014")
    end

    test "starts the header links with LinkedIn (the photo already goes home)", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<div class="links"><span><a href="https://linkedin.com/in/raulpe7eira">)
    end

    test "loads the tooltip script", %{resume: resume} do
      assert resume(:en_us, resume) =~ ~s(<script defer src="/assets/js/tooltip.js"></script>)
    end

    test "loads the career bar script", %{resume: resume} do
      assert resume(:en_us, resume) =~ ~s(<script defer src="/assets/js/timeline.js"></script>)
    end

    test "links the career bar to each company", %{resume: resume} do
      html = resume(:en_us, resume)

      assert html =~
               ~s(<a href="#xp-cloudwalk-inc-2024" aria-label="CloudWalk, Inc., Sep 2024 - Sep 2025">)

      assert html =~ ~s(<div class="it" id="xp-cloudwalk-inc-2024">)
    end

    test "loads the recommendations script", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<script defer src="/assets/js/recommendations.js"></script>)
    end

    test "marks the highlight inside the full recommendation", %{resume: resume} do
      assert resume(:en_us, resume) =~
               ~s(<p><span class="hit">Raul is that kind of professional that pushes the whole team forward.</span> Being)
    end

    test "leaves no whitespace between the stack chips", %{resume: resume} do
      assert resume(:en_us, resume) =~ "<span>Elixir</span><span>Phoenix</span>"
    end

    test "uses only logos that exist", %{resume: resume} do
      logos =
        ~r{src="/assets/images/logos/([\w-]+\.png)"}
        |> Regex.scan(resume(:en_us, resume), capture: :all_but_first)
        |> List.flatten()

      assert Enum.reject(logos, &File.exists?(Path.join("docs/assets/images/logos", &1))) == []
    end

    test "English page uses only icons defined in the sprite", %{resume: resume} do
      assert icon_refs(resume(:en_us, resume)) -- sprite_ids() == []
    end

    test "Portuguese page uses only icons defined in the sprite", %{resume: resume} do
      assert icon_refs(resume(:pt_br, resume)) -- sprite_ids() == []
    end

    test "leaves no template tags in the English page", %{resume: resume} do
      refute resume(:en_us, resume) =~ "<%"
    end

    test "leaves no template tags in the Portuguese page", %{resume: resume} do
      refute resume(:pt_br, resume) =~ "<%"
    end
  end

  describe "resume_pdf/3" do
    test "names the English PDF", %{resume: resume} do
      assert {"downloads/raul-pereira-da-silva-resume-en-us.pdf", _html} =
               Pages.resume_pdf(:en_us, resume, "/fonts")
    end

    test "names the Portuguese PDF", %{resume: resume} do
      assert {"downloads/raul-pereira-da-silva-resume-pt-br.pdf", _html} =
               Pages.resume_pdf(:pt_br, resume, "/fonts")
    end

    test "sets the English document title", %{resume: resume} do
      assert pdf(:en_us, resume) =~ "<title>Resume | Raul Pereira (raulpe7eira)</title>"
    end

    test "sets the Portuguese document title", %{resume: resume} do
      assert pdf(:pt_br, resume) =~ "<title>Currículo | Raul Pereira (raulpe7eira)</title>"
    end

    test "loads the fonts from fonts_dir", %{resume: resume} do
      assert pdf(:en_us, resume) =~ ~s{url("/fonts/inter-regular.woff2")}
    end

    test "condenses roles that ended up to 2012 under earlier experience", %{resume: resume} do
      assert pdf(:en_us, resume) =~
               ~s(<b><a href="https://atos.net">Atos</a></b><span>Senior System Analyst · )
    end

    test "keeps the full entry of roles that ended after 2012", %{resume: resume} do
      assert pdf(:en_us, resume) =~
               ~s(<div class="jh"><span><a href="https://www.brq.com">BRQ</a>)
    end

    test "joins references and stack on one line", %{resume: resume} do
      assert pdf(:en_us, resume) =~ "<i>Projects:</i> iSeatz &nbsp;·&nbsp; <i>Stack:</i> Elixir"
    end

    test "joins clients and projects on one line", %{resume: resume} do
      assert pdf(:en_us, resume) =~
               "Bioxxi &nbsp;·&nbsp; <i>Projects:</i> iSeatz (Arionkoder), ARCA (Fiocruz)"
    end

    test "leaves no template tags", %{resume: resume} do
      refute pdf(:en_us, resume) =~ "<%"
    end
  end

  describe "all/2" do
    test "renders every page and text file, loading the resume data by default" do
      assert Enum.map(Pages.all(), &elem(&1, 0)) == [
               "index.html",
               "resume/index.html",
               "privacy/index.html",
               "pt/index.html",
               "pt/resume/index.html",
               "pt/privacy/index.html",
               "llms.txt",
               "404.html"
             ]
    end

    test "renders every file from the given resume", %{resume: resume} do
      assert length(Pages.all(resume)) == 8
    end

    test "writes no _headers on GitHub Pages, which can't send them", %{resume: resume} do
      refute List.keymember?(Pages.all(resume), "_headers", 0)
    end

    test "writes _headers on Cloudflare Pages", %{resume: resume} do
      assert List.keymember?(Pages.all(resume, host: :cloudflare_pages), "_headers", 0)
    end

    test "puts the CSP in a <meta> of every page on GitHub Pages", %{resume: resume} do
      for {file, html} <- Pages.all(resume), String.ends_with?(file, ".html") do
        assert html =~ ~s(<meta http-equiv="Content-Security-Policy"), file
      end
    end

    test "leaves the CSP to _headers on Cloudflare Pages", %{resume: resume} do
      for {file, html} <- Pages.all(resume, host: :cloudflare_pages),
          String.ends_with?(file, ".html") do
        refute html =~ "Content-Security-Policy", file
      end
    end
  end

  describe "og_cards/0" do
    test "has a card for the home and the resume in each language" do
      assert Enum.map(Pages.og_cards(), &elem(&1, 0)) == [
               "assets/images/og-image.jpg",
               "assets/images/og-image-pt-br.jpg",
               "assets/images/og-image-resume-en-us.jpg",
               "assets/images/og-image-resume-pt-br.jpg"
             ]
    end

    test "writes the page title, job title and address on the resume card" do
      html = og_card("assets/images/og-image-resume-pt-br.jpg")

      assert html =~ ~s(<p class="heading">Currículo</p>)
      assert html =~ ~s(<p class="line">Engenheiro de Software</p>)
      assert html =~ ~s(<p class="domain">raulpe7eira.tech/pt/resume</p>)
    end

    test "writes the handle and job title on the home card" do
      html = og_card("assets/images/og-image.jpg")

      assert html =~ ~s(<p class="heading">raulpe7eira</p>)
      assert html =~ ~s(<p class="line">Software Engineer</p>)
    end

    test "loads the site's fonts and images from the site's root" do
      assert og_card("assets/images/og-image.jpg") =~ "url('/assets/images/cover.jpg')"
    end

    test "marks the card's language" do
      assert og_card("assets/images/og-image-pt-br.jpg") =~ ~s(<html lang="pt-BR">)
    end
  end

  describe "sitemap_pages/0" do
    test "lists each page with its URL, homes first" do
      assert Pages.sitemap_pages() == [
               {"index.html", "https://www.raulpe7eira.tech/"},
               {"pt/index.html", "https://www.raulpe7eira.tech/pt/"},
               {"resume/index.html", "https://www.raulpe7eira.tech/resume/"},
               {"pt/resume/index.html", "https://www.raulpe7eira.tech/pt/resume/"},
               {"privacy/index.html", "https://www.raulpe7eira.tech/privacy/"},
               {"pt/privacy/index.html", "https://www.raulpe7eira.tech/pt/privacy/"}
             ]
    end
  end

  describe "sitemap/1" do
    test "writes to sitemap.xml" do
      assert {"sitemap.xml", _xml} = Pages.sitemap(lastmods())
    end

    test "lists every page" do
      assert length(Regex.scan(~r{<loc>}, sitemap())) == 6
    end

    test "dates each page with its lastmod" do
      assert sitemap() =~
               ~r{<loc>https://www.raulpe7eira.tech/pt/resume/</loc>.*?<lastmod>2026-01-04</lastmod>}s
    end

    test "links the Portuguese alternate of each page" do
      assert sitemap() =~
               ~s(<xhtml:link rel="alternate" hreflang="pt-BR" href="https://www.raulpe7eira.tech/pt/resume/" />)
    end

    test "points x-default to the English page" do
      assert sitemap() =~
               ~s(<xhtml:link rel="alternate" hreflang="x-default" href="https://www.raulpe7eira.tech/resume/" />)
    end

    test "has no changefreq or priority" do
      refute sitemap() =~ ~r/changefreq|priority/
    end
  end

  describe "llms/1" do
    test "writes to llms.txt", %{resume: resume} do
      assert {"llms.txt", _text} = Pages.llms(resume)
    end

    test "links the Portuguese PDF", %{resume: resume} do
      assert llms(resume) =~
               "- [Resume PDF (PT)](https://www.raulpe7eira.tech/downloads/raul-pereira-da-silva-resume-pt-br.pdf)"
    end

    test "links the home page with a trailing slash", %{resume: resume} do
      assert llms(resume) =~ "- [Website](https://www.raulpe7eira.tech/)\n"
    end

    test "writes every link as a Markdown link", %{resume: resume} do
      refute llms(resume) =~ ~r/^- [^\[\n]+: /m
    end

    test "takes the career highlights from the data", %{resume: resume} do
      assert llms(resume) =~ "Career highlights: " <> resume.highlights.en_us
    end
  end

  describe "security/1" do
    test "writes to .well-known/security.txt" do
      assert {".well-known/security.txt", _text} = Pages.security(~U[2027-01-01 00:00:00Z])
    end

    test "gives the R3M Tech email as contact" do
      assert security() =~ "Contact: mailto:raul@r3m.tech\n"
    end

    test "states when it expires" do
      assert security() =~ "Expires: 2027-01-01T00:00:00Z\n"
    end

    test "points Canonical to its own URL" do
      assert security() =~ "Canonical: https://www.raulpe7eira.tech/.well-known/security.txt\n"
    end
  end

  describe "not_found/1" do
    test "puts the CSP before its redirect script" do
      [head, _rest] = String.split(not_found(), "<script", parts: 2)
      assert head =~ ~s(<meta http-equiv="Content-Security-Policy")
    end

    test "writes to 404.html" do
      assert {"404.html", _html} = Pages.not_found()
    end

    test "leads the title with the page, then the site name" do
      assert not_found() =~ "<title>Page not found | Raul Pereira (raulpe7eira)</title>"
    end

    test "maps the Portuguese home to its language" do
      assert not_found() =~ ~s(data-homes='{"/pt/":"pt-BR"}')
    end

    test "redirects with a script file in the head, before anything paints" do
      [head, _body] = String.split(not_found(), "</head>")
      assert head =~ ~s(<script src="/assets/js/404.js"></script>)
    end

    test "goes home without JavaScript" do
      assert not_found() =~
               ~s(<noscript><meta http-equiv="refresh" content="0; url=/" /></noscript>)
    end

    test "has no inline script but the theme snippet, and no inline style" do
      [_ | inline] = String.split(not_found(), "<script>")
      assert length(inline) == 1
      assert not_found() =~ ~S|<script>try{var t=localStorage.getItem("theme")|
      refute not_found() =~ ~r/<style|style="/
    end

    test "loads the site styles, then its own" do
      assert not_found() =~
               ~s(<link rel="stylesheet" href="/assets/css/base.css" />\n  <link rel="stylesheet" href="/assets/css/404.css" />)
    end

    test "is not indexed" do
      assert not_found() =~ ~s(<meta name="robots" content="noindex" />)
    end

    test "loads no analytics" do
      refute not_found() =~ "analytics.js"
      refute not_found() =~ ~s(id="consent")
    end

    test "is in the default locale" do
      assert not_found() =~ ~s(<html lang="en-US" )
    end

    test "has the message in every language" do
      assert not_found() =~ ~s(<h1><span class="oops">Oops!</span> Page not found</h1>)
      assert not_found() =~ ~s(<h1><span class="oops">Oops!</span> Página não encontrada</h1>)
    end

    test "has one block per language" do
      assert not_found() =~ ~s(<div class="locale" data-locale="en-US" lang="en-US">)
      assert not_found() =~ ~s(<div class="locale" data-locale="pt-BR" lang="pt-BR">)
    end

    test "links the header to the home of each language" do
      assert not_found() =~ ~s(<a class="profile-link" href="/" )
      assert not_found() =~ ~s(<a class="profile-link" href="/pt/" )
    end

    test "has no heading but the h1" do
      refute not_found() =~ ~r/<h[2-6]/
    end

    test "has the resume switch of each language" do
      assert not_found() =~ ~s(<a data-locale="en-US" class="page-btn" href="/resume/" )
      assert not_found() =~ ~s(<a data-locale="pt-BR" class="page-btn" href="/pt/resume/" )
    end

    test "switches language to the other home" do
      assert not_found() =~ ~s(class="lang-btn" href="/pt/" hreflang="pt-BR")
      assert not_found() =~ ~s(class="lang-btn" href="/" hreflang="en-US")
    end

    test "labels the language switch in the language it switches to" do
      assert not_found() =~ ~s(aria-label="EN, Ver em português")
      assert not_found() =~ ~s(aria-label="PT, View in English")
    end

    test "has the privacy shield of each language" do
      assert not_found() =~ ~s(<a data-locale="en-US" class="privacy-btn" href="/privacy/" )
      assert not_found() =~ ~s(<a data-locale="pt-BR" class="privacy-btn" href="/pt/privacy/" )
    end

    test "has the theme panel" do
      assert not_found() =~ ~s(id="theme-panel")
      assert not_found() =~ ~s(<script defer src="/assets/js/theme.js"></script>)
    end
  end

  describe "headers/0" do
    test "writes to _headers" do
      assert {"_headers", _text} = Pages.headers()
    end

    test "sends the full CSP" do
      assert headers() =~ "Content-Security-Policy: " <> Pages.csp(:header)
    end

    test "allows the inline theme script by its hash" do
      [_, script] = Regex.run(~r{<script>(.*?)</script>}, home(:en_us))
      hash = :sha256 |> :crypto.hash(script) |> Base.encode64()

      assert headers() =~ "script-src 'self' 'sha256-#{hash}'"
    end

    test "allows GA4 to load its script" do
      assert headers() =~ ~r/script-src [^;]*https:\/\/www\.googletagmanager\.com/
    end

    test "allows GA4 to send its hits" do
      assert headers() =~ ~r/connect-src [^;]*https:\/\/\*\.google-analytics\.com/
    end

    test "never allows inline code at large" do
      refute headers() =~ "unsafe-inline"
    end

    test "sends HSTS for a year with subdomains and without preload" do
      assert headers() =~ "Strict-Transport-Security: max-age=31536000; includeSubDomains\n"
    end

    test "keeps the pages.dev addresses out of search engines" do
      assert headers() =~ "https://:project.pages.dev/*\n  X-Robots-Tag: noindex"
    end
  end

  describe "csp/1" do
    test "keeps frame-ancestors in the header" do
      assert Pages.csp(:header) =~ "frame-ancestors 'none'"
    end

    test "leaves frame-ancestors out of the meta, where browsers ignore it" do
      refute Pages.csp(:meta) =~ "frame-ancestors"
    end

    test "never allows inline code at large" do
      refute Pages.csp(:meta) =~ "unsafe-inline"
    end
  end

  defp home(lang), do: lang |> Pages.home() |> elem(1)
  defp og_card(file), do: Pages.og_cards() |> Map.new() |> Map.fetch!(file)
  defp privacy(lang), do: lang |> Pages.privacy() |> elem(1)
  defp sitemap, do: lastmods() |> Pages.sitemap() |> elem(1)
  defp llms(resume), do: resume |> Pages.llms() |> elem(1)
  defp security, do: ~U[2027-01-01 00:00:00Z] |> Pages.security() |> elem(1)
  defp not_found, do: elem(Pages.not_found(), 1)
  defp headers, do: elem(Pages.headers(), 1)

  defp lastmods do
    Pages.sitemap_pages()
    |> Enum.with_index(1)
    |> Map.new(fn {{_file, url}, day} -> {url, Date.new!(2026, 1, day)} end)
  end

  defp resume(lang, resume), do: lang |> Pages.resume(resume) |> elem(1)
  defp pdf(lang, resume), do: lang |> Pages.resume_pdf(resume, "/fonts") |> elem(1)

  defp icon_refs(html) do
    ~r{<use href="/assets/icons\.svg#([\w-]+)"/>}
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
  end

  defp sprite_ids do
    ~r{<symbol id="([\w-]+)"}
    |> Regex.scan(File.read!("docs/assets/icons.svg"), capture: :all_but_first)
    |> List.flatten()
  end

  defp jsonld_node(html, type) do
    html |> jsonld() |> Map.fetch!("@graph") |> Enum.find(&(&1["@type"] == type))
  end

  defp jsonld(html) do
    [_, json] = Regex.run(~r{<script type="application/ld\+json">(.*?)</script>}s, html)
    JSON.decode!(json)
  end
end
