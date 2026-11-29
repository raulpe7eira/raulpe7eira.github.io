defmodule Mix.Tasks.Site.Check do
  @shortdoc "Checks docs/: resume PDFs up to date, then Prumo as in CI"
  @moduledoc """
  Checks the published site and fails listing the problems:

    * resume PDFs printed from older sources (see `Site.PdfStamp`): after
      changing `data/`, the resume templates, the Gettext text or the fonts,
      run `mix site.build` with the PDFs
    * everything Prumo (`r3m-tech/prumo`) checks: broken references, unused
      files, SEO, JSON-LD, manifest, the CSP, HTML. It runs the version and
      the options of the Prumo step in `.github/workflows/ci.yml` (see
      `Site.Prumo`), so `mix precommit` finds what CI would. Needs Node
      (`mise.toml`)

      mix site.check

  ## Options

    * `--root` - check another folder instead of `docs/`
    * `--no-prumo` - only the PDFs (CI, which runs Prumo as an Action)
  """
  use Mix.Task

  alias Site.PdfStamp
  alias Site.Prumo

  @workflow ".github/workflows/ci.yml"

  @impl Mix.Task
  def run(args) do
    {opts, _args} = OptionParser.parse!(args, strict: [root: :string, prumo: :boolean])
    root = Keyword.get(opts, :root, "docs")

    Mix.Task.run("compile")

    pdfs = check_pdfs(root)
    prumo = if Keyword.get(opts, :prumo, true), do: check_prumo(root), else: :ok

    case Enum.reject([pdfs, prumo], &(&1 == :ok)) do
      [] -> :ok
      errors -> Mix.raise(Enum.map_join(errors, "; ", fn {:error, reason} -> reason end))
    end
  end

  defp check_pdfs(root) do
    case PdfStamp.stale(root) do
      [] ->
        Mix.shell().info("#{root}/: resume PDFs up to date")

      stale ->
        for file <- stale, do: Mix.shell().error("#{file}: out of date, run `mix site.build`")
        {:error, "#{length(stale)} stale PDF(s) in #{root}/"}
    end
  end

  defp check_prumo(root) do
    workflow = if File.exists?(@workflow), do: File.read!(@workflow), else: ""
    ref = Prumo.ref(workflow) || "v1"
    args = Prumo.args(workflow)

    Mix.shell().info("Prumo @#{ref} " <> Enum.join(args, " "))

    # tests swap the runner (network and Node) for a fake one
    Application.get_env(:site, :prumo_cli, Prumo.Cli).run(root, args, ref)
  end
end
