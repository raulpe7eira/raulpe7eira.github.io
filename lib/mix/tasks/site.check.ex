defmodule Mix.Tasks.Site.Check do
  @shortdoc "Checks that the resume PDFs in docs/ match the current sources"
  @moduledoc """
  Fails listing the resume PDFs printed from older sources (see
  `Site.PdfStamp`): after changing `data/`, the resume templates, the Gettext
  text or the fonts, run `mix site.build` with the PDFs.

  The rest of `docs/` (broken references, unused files, SEO, HTML, ...) is
  checked by Prumo (`r3m-tech/prumo`), in CI and in the static-site skill's
  `qa.sh`.

      mix site.check

  ## Options

    * `--root` - check another folder instead of `docs/`
  """
  use Mix.Task

  alias Site.PdfStamp

  @impl Mix.Task
  def run(args) do
    {opts, _args} = OptionParser.parse!(args, strict: [root: :string])
    root = Keyword.get(opts, :root, "docs")

    Mix.Task.run("compile")

    case PdfStamp.stale(root) do
      [] ->
        Mix.shell().info("#{root}/: resume PDFs up to date")

      stale ->
        for file <- stale, do: Mix.shell().error("#{file}: out of date, run `mix site.build`")
        Mix.raise("#{length(stale)} stale PDF(s) in #{root}/")
    end
  end
end
