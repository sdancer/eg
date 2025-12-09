defmodule Nova.Namespace.Primitives do
  @moduledoc """
  Hardcoded primitive types for Nova.

  Primitives registered at init:
  - Nova.Primitive.Int (0 params)
  - Nova.Primitive.String (0 params)
  - Nova.Primitive.Bool (0 params)
  - Nova.Primitive.List (1 param: a)
  """

  alias Nova.Namespace.{Store, TypeDef, Constructor}

  @primitive_namespace "Nova.Primitive"

  @doc "Register all primitive types in the namespace store"
  def register do
    register_int()
    register_string()
    register_bool()
    register_list()
    :ok
  end

  @doc "Int type - arbitrary precision integer (BEAM bignum)"
  def register_int do
    typedef = TypeDef.new(@primitive_namespace, "Int", [], [])
    Store.put_type(typedef)
  end

  @doc "String type - UTF-8 binary"
  def register_string do
    typedef = TypeDef.new(@primitive_namespace, "String", [], [])
    Store.put_type(typedef)
  end

  @doc "Bool type - True/False"
  def register_bool do
    typedef =
      TypeDef.new(@primitive_namespace, "Bool", [], [
        Constructor.new("True", []),
        Constructor.new("False", [])
      ])

    Store.put_type(typedef)

    # Register True and False as constructors in the values table
    register_constructor(typedef, Enum.at(typedef.constructors, 0))
    register_constructor(typedef, Enum.at(typedef.constructors, 1))
  end

  @doc "List type - polymorphic list"
  def register_list do
    # List doesn't have Nova-level constructors - it uses BEAM's native list
    # The constructors Cons and Nil are implicit
    typedef = TypeDef.new(@primitive_namespace, "List", ["a"], [])
    Store.put_type(typedef)
  end

  # Helper to register a constructor as a value entry
  defp register_constructor(typedef, constructor) do
    alias Nova.Namespace.Entry

    scheme = TypeDef.constructor_scheme(typedef, constructor)

    entry =
      Entry.constructor(
        typedef.namespace,
        constructor.name,
        scheme
      )

    Store.put_value(entry)
  end

  # Type helpers for use in other modules

  @doc "Get the Int type"
  def int_type, do: {:tcon, "Nova.Primitive.Int", []}

  @doc "Get the String type"
  def string_type, do: {:tcon, "Nova.Primitive.String", []}

  @doc "Get the Bool type"
  def bool_type, do: {:tcon, "Nova.Primitive.Bool", []}

  @doc "Get a List type with element type"
  def list_type(elem_type), do: {:tcon, "Nova.Primitive.List", [elem_type]}
end
