defmodule Nova.Namespace.ServiceTest do
  use ExUnit.Case, async: false

  alias Nova.Namespace.{Service, TypeDef, Constructor}
  alias Nova.AST.{Scheme, Type, UntypedExpr}

  setup do
    Service.init()
    Service.reset()
    :ok
  end

  describe "init/0" do
    test "registers primitive types" do
      # Int
      assert {:ok, int_def} = Service.get_type("Nova.Primitive", "Int")
      assert int_def.name == "Int"
      assert int_def.params == []

      # String
      assert {:ok, string_def} = Service.get_type("Nova.Primitive", "String")
      assert string_def.name == "String"

      # Bool
      assert {:ok, bool_def} = Service.get_type("Nova.Primitive", "Bool")
      assert bool_def.name == "Bool"
      assert length(bool_def.constructors) == 2

      # Bool constructors registered as values
      assert {:ok, true_entry} = Service.get_value("Nova.Primitive", "True")
      assert true_entry.status == :constructor

      assert {:ok, false_entry} = Service.get_value("Nova.Primitive", "False")
      assert false_entry.status == :constructor

      # List
      assert {:ok, list_def} = Service.get_type("Nova.Primitive", "List")
      assert list_def.name == "List"
      assert list_def.params == ["a"]
    end
  end

  describe "declare_function/3" do
    test "creates a placeholder entry" do
      scheme = Scheme.poly(["a"], Type.tfun(Type.tvar("a"), Type.tvar("a")))

      assert {:ok, entry} = Service.declare_function("Nova.Math", "identity", scheme)
      assert entry.name == "identity"
      assert entry.namespace == "Nova.Math"
      assert entry.status == :placeholder
      assert entry.typed_expr == nil
      assert entry.scheme == scheme
    end

    test "returns error if already declared" do
      scheme = Scheme.mono(Type.int())

      assert {:ok, _} = Service.declare_function("Nova.Math", "x", scheme)
      assert {:error, {:already_declared, "Nova.Math", "x"}} =
               Service.declare_function("Nova.Math", "x", scheme)
    end
  end

  describe "define_function/3" do
    test "defines a previously declared function" do
      scheme = Scheme.mono(Type.tfun(Type.int(), Type.int()))
      expr = UntypedExpr.lam(["x"], UntypedExpr.var("x"))

      assert {:ok, _} = Service.declare_function("Nova.Math", "identity", scheme)
      assert {:ok, entry} = Service.define_function("Nova.Math", "identity", expr)

      assert entry.status == :defined
      assert entry.typed_expr != nil
    end

    test "returns error if not declared" do
      expr = UntypedExpr.lam(["x"], UntypedExpr.var("x"))

      assert {:error, {:not_declared, "Nova.Math", "unknown"}} =
               Service.define_function("Nova.Math", "unknown", expr)
    end

    test "returns error if already defined" do
      scheme = Scheme.mono(Type.int())
      expr = UntypedExpr.lit(42)

      Service.declare_function("Nova.Math", "x", scheme)
      Service.define_function("Nova.Math", "x", expr)

      assert {:error, {:already_defined, "Nova.Math", "x"}} =
               Service.define_function("Nova.Math", "x", expr)
    end

    test "returns error if trying to redefine constructor" do
      # Bool's True is a constructor
      expr = UntypedExpr.lit(true)

      assert {:error, {:is_constructor, "Nova.Primitive", "True"}} =
               Service.define_function("Nova.Primitive", "True", expr)
    end
  end

  describe "add_function/4" do
    test "adds a function in one step" do
      expr = UntypedExpr.lam(["x"], UntypedExpr.var("x"))

      assert {:ok, entry} = Service.add_function("Nova.Math", "id", expr)
      assert entry.status == :defined
      assert entry.name == "id"
    end

    test "adds function with annotation" do
      expr = UntypedExpr.lam(["x"], UntypedExpr.var("x"))
      annotation = Type.tfun(Type.int(), Type.int())

      assert {:ok, entry} = Service.add_function("Nova.Math", "intId", expr, annotation)
      assert entry.status == :defined
    end

    test "returns error if already exists" do
      expr = UntypedExpr.lit(42)

      Service.add_function("Nova.Math", "x", expr)

      assert {:error, {:already_declared, "Nova.Math", "x"}} =
               Service.add_function("Nova.Math", "x", expr)
    end
  end

  describe "add_type/1" do
    test "adds a type definition" do
      typedef = TypeDef.new("Nova.Core", "Option", ["a"], [
        Constructor.new("Some", [Type.tvar("a")]),
        Constructor.new("None", [])
      ])

      assert {:ok, ^typedef} = Service.add_type(typedef)
      assert {:ok, ^typedef} = Service.get_type("Nova.Core", "Option")
    end

    test "registers constructors as values" do
      typedef = TypeDef.new("Nova.Core", "Option", ["a"], [
        Constructor.new("Some", [Type.tvar("a")]),
        Constructor.new("None", [])
      ])

      Service.add_type(typedef)

      # Some : ∀a. a -> Option a
      assert {:ok, some_entry} = Service.get_value("Nova.Core", "Some")
      assert some_entry.status == :constructor
      assert some_entry.scheme.forall == ["a"]

      # None : ∀a. Option a
      assert {:ok, none_entry} = Service.get_value("Nova.Core", "None")
      assert none_entry.status == :constructor
      assert none_entry.scheme.forall == ["a"]
    end

    test "returns error if type already exists" do
      typedef = TypeDef.new("Nova.Core", "Option", ["a"], [])

      Service.add_type(typedef)

      assert {:error, {:type_already_exists, "Nova.Core", "Option"}} =
               Service.add_type(typedef)
    end
  end

  describe "lookup_value/1" do
    test "looks up by qualified name" do
      scheme = Scheme.mono(Type.int())
      Service.declare_function("Nova.Math", "pi", scheme)

      assert {:ok, entry} = Service.lookup_value(["Nova", "Math", "pi"])
      assert entry.name == "pi"
    end

    test "returns error for unknown name" do
      assert {:error, :not_found} = Service.lookup_value(["Nova", "Unknown", "x"])
    end
  end

  describe "lookup_type/1" do
    test "looks up by qualified name" do
      typedef = TypeDef.new("Nova.Core", "Maybe", ["a"], [])
      Service.add_type(typedef)

      assert {:ok, ^typedef} = Service.lookup_type(["Nova", "Core", "Maybe"])
    end

    test "returns error for unknown type" do
      assert {:error, :not_found} = Service.lookup_type(["Nova", "Unknown", "Type"])
    end
  end

  describe "build_env_for_expr/1" do
    test "collects qualified references" do
      # Register a function
      scheme = Scheme.mono(Type.tfun(Type.int(), Type.int()))
      Service.declare_function("Nova.Math", "double", scheme)

      # Expression that references it
      expr = UntypedExpr.app(
        UntypedExpr.qual(["Nova", "Math", "double"]),
        [UntypedExpr.lit(21)]
      )

      assert {:ok, env} = Service.build_env_for_expr(expr)
      assert Map.has_key?(env, "Nova.Math.double")
    end

    test "returns error for undefined reference" do
      expr = UntypedExpr.app(
        UntypedExpr.qual(["Nova", "Unknown", "func"]),
        [UntypedExpr.lit(1)]
      )

      assert {:error, {:undefined_reference, ["Nova", "Unknown", "func"]}} =
               Service.build_env_for_expr(expr)
    end
  end
end
