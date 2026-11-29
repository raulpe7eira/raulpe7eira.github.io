defmodule Site.Prumo.Cli do
  @moduledoc """
  Runs Prumo's CLI on a folder with Node, at the version CI pins (a commit
  SHA, read from the workflow by `Site.Prumo.ref/1`): the code that runs on
  the developer's machine only changes when a reviewed PR bumps the pin.

  A commit's CLI never changes, so it is downloaded once into
  `_build/prumo/<sha>.mjs` and reused (offline too). A tag moves, so it is
  downloaded on every run, falling back to the last copy when offline.
  Left out of coverage: it needs the network and Node.
  """

  @doc """
  Runs Prumo on `root` with `args`, printing every line but the passing
  checks. Returns `:ok`, or `{:error, reason}` when a check fails or Prumo
  can't run.
  """
  def run(root, args, ref) do
    with {:ok, node} <- find_node(),
         {:ok, cli} <- cli(ref) do
      {output, status} = System.cmd(node, [cli, root | args], stderr_to_stdout: true)

      output
      |> String.split("\n", trim: true)
      |> Enum.reject(&String.starts_with?(&1, "PASS"))
      |> Enum.each(fn line -> Mix.shell().info(line) end)

      if status == 0, do: :ok, else: {:error, "Prumo found problems in #{root}/"}
    end
  end

  defp find_node do
    case System.find_executable("node") do
      nil -> {:error, "Prumo needs Node (pinned in mise.toml: run `mise install`)"}
      node -> {:ok, node}
    end
  end

  # saved as .mjs: the CLI is an ES module
  defp cli(ref) do
    path = Path.expand(Path.join([Mix.Project.build_path(), "..", "prumo", ref <> ".mjs"]))

    if commit?(ref) and File.exists?(path), do: {:ok, path}, else: fetch(ref, path)
  end

  defp commit?(ref), do: ref =~ ~r/^[0-9a-f]{40}$/

  defp fetch(ref, path) do
    case download(ref) do
      {:ok, body} ->
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, body)
        {:ok, path}

      {:error, reason} ->
        if File.exists?(path) do
          Mix.shell().info("Prumo: download failed (#{reason}), using the copy in #{path}")
          {:ok, path}
        else
          {:error, "can't download Prumo (#{reason}) and there is no local copy"}
        end
    end
  end

  defp download(ref) do
    {:ok, _apps} = Application.ensure_all_started([:inets, :ssl])
    url = ~c"https://raw.githubusercontent.com/r3m-tech/prumo/#{ref}/dist/cli.js"

    ssl = [
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
    ]

    case :httpc.request(:get, {url, []}, [ssl: ssl, timeout: 15_000], body_format: :binary) do
      {:ok, {{_version, 200, _reason}, _headers, body}} -> {:ok, body}
      {:ok, {{_version, status, _reason}, _headers, _body}} -> {:error, "HTTP #{status}"}
      {:error, reason} -> {:error, inspect(reason)}
    end
  end
end
