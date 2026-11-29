defmodule Site.PrumoTest do
  use ExUnit.Case, async: true

  alias Site.Prumo

  @workflow """
  jobs:
    site:
      steps:
        - uses: actions/checkout@v7
        - name: Prumo
          if: ${{ !cancelled() }}
          uses: r3m-tech/prumo@v1
          with:
            host: github-pages
            creator: "https://www.r3m.tech/#org"
            # embedded by the resume PDF only
            ignore-unused: |
              assets/fonts/inter-bold.woff2
              assets/images/logo*.svg
            html-validate: false
            fail-on-warning: true
        - name: Next step
          with:
            host: cloudflare-pages
  """

  describe "ref/1" do
    test "reads the version the step is pinned to" do
      assert Prumo.ref(@workflow) == "v1"
    end

    test "reads a commit SHA, without its version comment" do
      workflow =
        "      - uses: r3m-tech/prumo@bb7064743cce8b168ca2e493edfdf73c3bba8dd5 # v1.1.2\n"

      assert Prumo.ref(workflow) == "bb7064743cce8b168ca2e493edfdf73c3bba8dd5"
    end

    test "is nil when the workflow doesn't run Prumo" do
      assert Prumo.ref("      - uses: actions/checkout@v7\n") == nil
    end

    test "this repo's workflow pins Prumo to a commit" do
      assert ".github/workflows/ci.yml" |> File.read!() |> Prumo.ref() =~ ~r/^[0-9a-f]{40}$/
    end
  end

  describe "pin/1" do
    test "returns the commit the step is pinned to" do
      workflow =
        "      - uses: r3m-tech/prumo@bb7064743cce8b168ca2e493edfdf73c3bba8dd5 # v1.1.2\n"

      assert Prumo.pin(workflow) == {:ok, "bb7064743cce8b168ca2e493edfdf73c3bba8dd5"}
    end

    test "refuses a tag, which can be moved to other code" do
      assert {:error, "Prumo is pinned to v1, not to a commit SHA" <> _rest} =
               Prumo.pin(@workflow)
    end

    test "refuses a workflow without the step instead of falling back to a version" do
      assert {:error, "no r3m-tech/prumo step found" <> _rest} = Prumo.pin("")
    end
  end

  describe "args/1" do
    test "passes the step's options as flags" do
      assert ["--creator", "https://www.r3m.tech/#org", "--host", "github-pages" | _rest] =
               Prumo.args(@workflow)
    end

    test "passes every ignore-unused glob" do
      assert Prumo.args(@workflow)
             |> Enum.chunk_every(2)
             |> Enum.filter(&(hd(&1) == "--ignore-unused")) ==
               [
                 ["--ignore-unused", "assets/fonts/inter-bold.woff2"],
                 ["--ignore-unused", "assets/images/logo*.svg"]
               ]
    end

    test "turns html-validate off and fail-on-warning on" do
      assert Enum.take(Prumo.args(@workflow), -2) == ["--no-html-validate", "--fail-on-warning"]
    end

    test "ignores the inputs of other steps" do
      refute "cloudflare-pages" in Prumo.args(@workflow)
    end

    test "reads a step that starts with uses" do
      workflow = """
          - uses: r3m-tech/prumo@v1
            with:
              host: github-pages
          - uses: actions/checkout@v7
      """

      assert Prumo.args(workflow) == ["--host", "github-pages"]
    end

    test "passes nothing for a step without inputs" do
      assert Prumo.args("      - uses: r3m-tech/prumo@v1\n") == []
    end

    test "passes nothing when the workflow doesn't run Prumo" do
      assert Prumo.args("      - uses: actions/checkout@v7\n") == []
    end

    test "reads this repo's workflow" do
      args = ".github/workflows/ci.yml" |> File.read!() |> Prumo.args()

      assert args == [
               "--host",
               "github-pages",
               "--ignore-unused",
               "assets/fonts/inter-bold.woff2"
             ]
    end
  end
end
