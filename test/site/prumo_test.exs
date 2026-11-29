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
