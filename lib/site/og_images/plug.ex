defmodule Site.OgImages.Plug do
  @moduledoc """
  Serves `docs/` like `Site.Server`, plus `/__og?file=<card file>`, the HTML of
  that social card (`Site.Pages.og_cards/0`), which `Site.OgImages` captures.
  Served from the same origin as the site, the card loads its fonts and images.
  """

  @behaviour Plug

  import Plug.Conn

  @path "/__og"

  @impl Plug
  def init(opts) do
    %{
      server: Site.Server.init(root: Keyword.get(opts, :root, "docs")),
      cards: Map.new(Keyword.get(opts, :cards, []))
    }
  end

  @impl Plug
  def call(%{request_path: @path} = conn, %{cards: cards}) do
    case Map.fetch(cards, fetch_query_params(conn).query_params["file"]) do
      {:ok, html} ->
        conn |> put_resp_content_type("text/html") |> send_resp(200, html) |> halt()

      :error ->
        conn |> send_resp(404, "no such card") |> halt()
    end
  end

  def call(conn, %{server: server}), do: Site.Server.call(conn, server)

  @doc "Path of the HTML of the card captured into `file`."
  def path(file), do: @path <> "?" <> URI.encode_query(file: file)
end
