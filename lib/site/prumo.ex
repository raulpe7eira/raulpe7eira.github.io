defmodule Site.Prumo do
  @moduledoc """
  Prumo (`r3m-tech/prumo`) checks `docs/` against the static-site standard:
  references, unused files, SEO, JSON-LD, manifest, the CSP, HTML. CI runs
  it as a GitHub Action; `mix site.check` runs its CLI locally
  (`Site.Prumo.Cli`) with the same version (`ref/1`, the commit the Action
  is pinned to) and the same options (`args/1`, the Action's `with:`), both
  read from `.github/workflows/ci.yml`, so local and CI never disagree.
  """

  @options %{"host" => "--host", "site" => "--site", "creator" => "--creator"}

  @doc """
  The version of the `r3m-tech/prumo` step in `workflow` (what follows the
  `@`: a commit SHA, or a tag); `nil` when there is no such step.
  """
  def ref(workflow) do
    case Regex.run(~r{^\s*(?:-\s+)?uses:\s*["']?r3m-tech/prumo@([^\s"'#]+)}m, workflow) do
      [_line, ref] -> ref
      nil -> nil
    end
  end

  @doc """
  The commit the `r3m-tech/prumo` step in `workflow` is pinned to, as
  `{:ok, sha}`. Fails closed: a step pinned to a tag (which can be moved to
  unreviewed code), or no step found, is `{:error, reason}`, never a
  fallback version, since `mix site.check` runs that code locally.
  """
  def pin(workflow) do
    case ref(workflow) do
      nil ->
        {:error, "no r3m-tech/prumo step found in the workflow, so Prumo's version is unknown"}

      ref ->
        if ref =~ ~r/^[0-9a-f]{40}$/,
          do: {:ok, ref},
          else: {:error, "Prumo is pinned to #{ref}, not to a commit SHA: pin it in the workflow"}
    end
  end

  @doc """
  The CLI arguments for the `with:` of the `r3m-tech/prumo` step in
  `workflow` (the YAML text of a workflow); `[]` when there is no such step.
  """
  def args(workflow) do
    inputs = workflow |> String.split("\n") |> inputs()

    options =
      for {input, flag} <- @options,
          value = inputs[input],
          value not in [nil, ""],
          do: [flag, value]

    ignored =
      for glob <- String.split(inputs["ignore-unused"] || "", "\n", trim: true),
          do: ["--ignore-unused", String.trim(glob)]

    flags =
      Enum.filter(
        [
          inputs["html-validate"] == "false" && "--no-html-validate",
          inputs["fail-on-warning"] == "true" && "--fail-on-warning"
        ],
        & &1
      )

    List.flatten(Enum.sort(options) ++ ignored ++ flags)
  end

  # The `with:` inputs of the Prumo step, as %{"input" => "value"}
  defp inputs(lines) do
    case Enum.split_while(lines, &(not prumo_step?(&1))) do
      {_before, []} -> %{}
      {_before, [uses | rest]} -> rest |> step(column(uses)) |> with_block() |> parse(%{})
    end
  end

  defp prumo_step?(line), do: line =~ ~r{^\s*(-\s+)?uses:\s*["']?r3m-tech/prumo@}

  # the lines of the step: until one less indented than its keys (the next step or job)
  defp step(lines, column), do: Enum.take_while(lines, &(blank?(&1) or indent(&1) >= column))

  defp with_block(lines) do
    case Enum.split_while(lines, &(String.trim(&1) != "with:")) do
      {_before, []} ->
        []

      {_before, [with_line | rest]} ->
        Enum.take_while(rest, &(blank?(&1) or indent(&1) > indent(with_line)))
    end
  end

  defp parse([], inputs), do: inputs

  defp parse([line | rest], inputs) do
    case Regex.run(~r/^\s*([\w-]+):\s*(.*?)\s*$/, line) do
      [_line, key, block] when block in ["|", "|-", ">", ">-"] ->
        {body, rest} = Enum.split_while(rest, &(blank?(&1) or indent(&1) > indent(line)))
        parse(rest, Map.put(inputs, key, body |> Enum.reject(&comment?/1) |> Enum.join("\n")))

      [_line, key, value] ->
        parse(rest, Map.put(inputs, key, unquote_value(value)))

      nil ->
        parse(rest, inputs)
    end
  end

  defp unquote_value(value) do
    value
    |> String.replace(~r/\s+#.*$/, "")
    |> String.trim()
    |> String.trim(~s("))
    |> String.trim("'")
  end

  # the column where a line's key starts (after any "- ")
  defp column(line), do: line |> String.replace(~r/^(\s*)-\s+/, "\\1  ") |> indent()

  defp indent(line), do: byte_size(line) - byte_size(String.trim_leading(line))
  defp blank?(line), do: String.trim(line) == ""
  defp comment?(line), do: line |> String.trim_leading() |> String.starts_with?("#")
end
