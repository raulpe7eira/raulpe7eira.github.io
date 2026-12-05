defmodule Site.OgImages.PlugTest do
  use ExUnit.Case, async: true

  import Plug.Test

  alias Site.OgImages.Plug, as: CardPlug

  @moduletag :tmp_dir

  @file_name "assets/images/og-image.jpg"

  setup %{tmp_dir: root} do
    File.write!(Path.join(root, "index.html"), "<body>home</body>")
    File.write!(Path.join(root, "404.html"), "not found")
    %{opts: CardPlug.init(root: root, cards: [{@file_name, "<p>card</p>"}])}
  end

  describe "call/2" do
    test "serves the card's HTML at its path", %{opts: opts} do
      assert request(CardPlug.path(@file_name), opts).resp_body == "<p>card</p>"
    end

    test "serves the card as HTML", %{opts: opts} do
      assert {"content-type", "text/html; charset=utf-8"} in request(
               CardPlug.path(@file_name),
               opts
             ).resp_headers
    end

    test "answers 404 for an unknown card", %{opts: opts} do
      assert request(CardPlug.path("assets/images/nope.jpg"), opts).status == 404
    end

    test "serves the site's files like Site.Server", %{opts: opts} do
      assert request("/", opts).resp_body == "<body>home</body>"
    end
  end

  describe "path/1" do
    test "passes the card file as a query parameter" do
      assert CardPlug.path(@file_name) == "/__og?file=assets%2Fimages%2Fog-image.jpg"
    end
  end

  defp request(path, opts), do: :get |> conn(path) |> CardPlug.call(opts)
end
