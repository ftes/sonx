defmodule Sonx.LivebookTest do
  use ExUnit.Case, async: true

  test "the demo requirement admits the version being documented" do
    notebook = File.read!("notebooks/demo.livemd")
    [_, requirement] = Regex.run(~r/\{:sonx, "([^"]+)"\}/, notebook)
    assert Version.match?(Mix.Project.config()[:version], requirement)
  end

  test "ExDoc publishes the demo's attachments beside the notebook" do
    assert Mix.Project.config()[:docs][:assets]["notebooks/files"] == "files"
    [_, metadata] = Regex.run(~r/<!-- livebook:(.*) -->/, File.read!("notebooks/demo.livemd"))

    for %{"type" => "attachment", "name" => name} <- JSON.decode!(metadata)["file_entries"] do
      assert File.regular?(Path.join("notebooks/files", name))
    end
  end
end
