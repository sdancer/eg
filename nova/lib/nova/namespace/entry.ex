defmodule Nova.Namespace.Entry do
  @moduledoc """
  A value entry in the namespace. Can be:
  - Placeholder: signature declared, no implementation yet
  - Defined: signature + typed implementation
  - Constructor: auto-generated from type definition
  """

  alias Nova.AST.{Scheme, TypedExpr}

  @type status :: :placeholder | :defined | :constructor

  @type t :: %__MODULE__{
          name: String.t(),
          namespace: String.t(),
          scheme: Scheme.t(),
          typed_expr: TypedExpr.t() | nil,
          status: status()
        }

  @enforce_keys [:name, :namespace, :scheme, :status]
  defstruct [:name, :namespace, :scheme, :typed_expr, :status]

  @doc "Create a placeholder entry (signature only, no implementation)"
  def placeholder(namespace, name, scheme) do
    %__MODULE__{
      name: name,
      namespace: namespace,
      scheme: scheme,
      typed_expr: nil,
      status: :placeholder
    }
  end

  @doc "Create a defined entry (signature + implementation)"
  def defined(namespace, name, scheme, typed_expr) do
    %__MODULE__{
      name: name,
      namespace: namespace,
      scheme: scheme,
      typed_expr: typed_expr,
      status: :defined
    }
  end

  @doc "Create a constructor entry (auto-generated from type definition)"
  def constructor(namespace, name, scheme) do
    %__MODULE__{
      name: name,
      namespace: namespace,
      scheme: scheme,
      typed_expr: nil,
      status: :constructor
    }
  end

  @doc "Check if an entry is a placeholder"
  def placeholder?(%__MODULE__{status: :placeholder}), do: true
  def placeholder?(_), do: false

  @doc "Check if an entry is defined"
  def defined?(%__MODULE__{status: :defined}), do: true
  def defined?(_), do: false

  @doc "Check if an entry is a constructor"
  def constructor?(%__MODULE__{status: :constructor}), do: true
  def constructor?(_), do: false

  @doc "Get the qualified name as a list"
  def qualified_name(%__MODULE__{namespace: ns, name: name}) do
    String.split(ns, ".") ++ [name]
  end
end
