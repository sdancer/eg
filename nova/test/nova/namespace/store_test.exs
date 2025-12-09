defmodule Nova.Namespace.StoreTest do
  use ExUnit.Case, async: false

  alias Nova.Namespace.{Store, Entry, TypeDef, Constructor}
  alias Nova.AST.{Scheme, Type}

  setup do
    Store.init()
    Store.reset()
    :ok
  end

  describe "values (Entry)" do
    test "put and get value" do
      scheme = Scheme.poly(["a"], Type.tfun(Type.tvar("a"), Type.tvar("a")))
      entry = Entry.placeholder("Nova.Math", "identity", scheme)

      assert :ok = Store.put_value(entry)
      assert {:ok, ^entry} = Store.get_value("Nova.Math", "identity")
    end

    test "get non-existent value returns error" do
      assert {:error, :not_found} = Store.get_value("Nova.Math", "nonexistent")
    end

    test "value_exists?" do
      scheme = Scheme.mono(Type.int())
      entry = Entry.placeholder("Nova.Math", "x", scheme)

      refute Store.value_exists?("Nova.Math", "x")
      Store.put_value(entry)
      assert Store.value_exists?("Nova.Math", "x")
    end

    test "delete_value" do
      scheme = Scheme.mono(Type.int())
      entry = Entry.placeholder("Nova.Math", "x", scheme)

      Store.put_value(entry)
      assert Store.value_exists?("Nova.Math", "x")

      Store.delete_value("Nova.Math", "x")
      refute Store.value_exists?("Nova.Math", "x")
    end

    test "all_values_in_namespace" do
      scheme = Scheme.mono(Type.int())
      entry1 = Entry.placeholder("Nova.Math", "x", scheme)
      entry2 = Entry.placeholder("Nova.Math", "y", scheme)
      entry3 = Entry.placeholder("Nova.Other", "z", scheme)

      Store.put_value(entry1)
      Store.put_value(entry2)
      Store.put_value(entry3)

      values = Store.all_values_in_namespace("Nova.Math")
      assert length(values) == 2
      assert Enum.any?(values, &(&1.name == "x"))
      assert Enum.any?(values, &(&1.name == "y"))
    end

    test "lookup_value by qualified name" do
      scheme = Scheme.mono(Type.int())
      entry = Entry.placeholder("Nova.Math", "double", scheme)

      Store.put_value(entry)
      assert {:ok, ^entry} = Store.lookup_value(["Nova", "Math", "double"])
    end
  end

  describe "types (TypeDef)" do
    test "put and get type" do
      typedef = TypeDef.new("Nova.Core", "Option", ["a"], [
        Constructor.new("Some", [Type.tvar("a")]),
        Constructor.new("None", [])
      ])

      assert :ok = Store.put_type(typedef)
      assert {:ok, ^typedef} = Store.get_type("Nova.Core", "Option")
    end

    test "get non-existent type returns error" do
      assert {:error, :not_found} = Store.get_type("Nova.Core", "Nonexistent")
    end

    test "type_exists?" do
      typedef = TypeDef.new("Nova.Core", "Result", ["a", "e"], [])

      refute Store.type_exists?("Nova.Core", "Result")
      Store.put_type(typedef)
      assert Store.type_exists?("Nova.Core", "Result")
    end

    test "all_types_in_namespace" do
      typedef1 = TypeDef.new("Nova.Core", "Option", ["a"], [])
      typedef2 = TypeDef.new("Nova.Core", "Result", ["a", "e"], [])
      typedef3 = TypeDef.new("Nova.Other", "Foo", [], [])

      Store.put_type(typedef1)
      Store.put_type(typedef2)
      Store.put_type(typedef3)

      types = Store.all_types_in_namespace("Nova.Core")
      assert length(types) == 2
      assert Enum.any?(types, &(&1.name == "Option"))
      assert Enum.any?(types, &(&1.name == "Result"))
    end

    test "lookup_type by qualified name" do
      typedef = TypeDef.new("Nova.Core", "List", ["a"], [])

      Store.put_type(typedef)
      assert {:ok, ^typedef} = Store.lookup_type(["Nova", "Core", "List"])
    end
  end

  describe "reset" do
    test "clears all entries" do
      scheme = Scheme.mono(Type.int())
      entry = Entry.placeholder("Nova.Math", "x", scheme)
      typedef = TypeDef.new("Nova.Core", "Option", ["a"], [])

      Store.put_value(entry)
      Store.put_type(typedef)

      assert Store.value_exists?("Nova.Math", "x")
      assert Store.type_exists?("Nova.Core", "Option")

      Store.reset()

      refute Store.value_exists?("Nova.Math", "x")
      refute Store.type_exists?("Nova.Core", "Option")
    end
  end
end
