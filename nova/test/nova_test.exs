defmodule NovaTest do
  use ExUnit.Case, async: false

  test "init initializes the namespace service" do
    assert :ok = Nova.init()
  end

  test "reset clears and reinitializes" do
    Nova.init()
    assert :ok = Nova.reset()
  end
end
