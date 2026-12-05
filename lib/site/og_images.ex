defmodule Site.OgImages do
  @moduledoc """
  Captures the social cards (`og:image`, 1200×630 JPEG) of `Site.Pages.og_cards/0`
  into `docs/assets/images/og-image*.jpg`: one per page with a card of its own
  (home and resume) and language.

  Serves `docs/` with `Site.OgImages.Plug`, which also serves each card's HTML
  (it loads the site's fonts, cover photo and avatar), and captures it with
  headless Chrome (ChromicPDF; set `CHROME` to its path if it isn't found), so,
  like `Site.Screenshots`, it is left out of the coverage report
  (`coveralls.json`). WhatsApp skips images over about 300 KB, so a bigger card
  is reported.
  """

  alias Site.OgImages.Plug, as: CardPlug

  @port 8766
  @width 1200
  @height 630
  @max_bytes 300_000

  @doc "Captures every card into `root`. Returns the written paths."
  def build(root \\ "docs") do
    cards = Site.Pages.og_cards()

    {:ok, server} =
      Bandit.start_link(
        plug: {CardPlug, root: root, cards: cards},
        port: @port,
        startup_log: false
      )

    # Chrome only paints what fits its window
    options = Keyword.put(chrome_options(), :chrome_args, append: "--window-size=1600,1200")
    {:ok, chrome} = Supervisor.start_link([{ChromicPDF, options}], strategy: :one_for_one)

    try do
      Enum.map(cards, fn {file, _html} -> capture(file, root) end)
    after
      Supervisor.stop(chrome)
      Supervisor.stop(server)
    end
  end

  defp capture(file, root) do
    {:ok, data} =
      ChromicPDF.capture_screenshot({:url, "http://localhost:#{@port}" <> CardPlug.path(file)},
        capture_screenshot: %{
          format: "jpeg",
          quality: 85,
          clip: %{x: 0, y: 0, width: @width, height: @height, scale: 1}
        }
      )

    binary = Base.decode64!(data)

    if byte_size(binary) > @max_bytes,
      do: IO.warn("#{file} is #{byte_size(binary)} bytes; WhatsApp skips images over ~300 KB")

    path = Path.join(root, file)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, binary)
    path
  end

  defp chrome_options do
    case System.get_env("CHROME") do
      nil -> []
      path -> [chrome_executable: path]
    end
  end
end
