defmodule Nova.Namespace.Constructor do
  @moduledoc """
  A constructor for a type definition.

  Example: `Some` in `type Option a = Some a | None`
  - name: "Some"
  - fields: [{:tvar, "a"}]
  """

  alias Nova.AST.Type

  @type t :: %__MODULE__{
          name: String.t(),
          fields: [Type.t()]
        }

  @enforce_keys [:name, :fields]
  defstruct [:name, :fields]

  @doc "Create a constructor with fields (product type)"
  def new(name, fields \\ []) do
    %__MODULE__{name: name, fields: fields}
  end
end

defmodule Nova.Namespace.TypeDef do
  @moduledoc """
  A type definition in the namespace.

  Example: `type Option a = Some a | None`
  - name: "Option"
  - namespace: "Nova.Core"
  - params: ["a"]
  - constructors: [Constructor{name: "Some", fields: [tvar("a")]}, Constructor{name: "None", fields: []}]
  """

  alias Nova.Namespace.Constructor
  alias Nova.AST.{Type, Scheme}

  @type t :: %__MODULE__{
          name: String.t(),
          namespace: String.t(),
          params: [String.t()],
          constructors: [Constructor.t()]
        }

  @enforce_keys [:name, :namespace, :params, :constructors]
  defstruct [:name, :namespace, :params, :constructors]

  @doc "Create a new type definition"
  def new(namespace, name, params, constructors) do
    %__MODULE__{
      namespace: namespace,
      name: name,
      params: params,
      constructors: constructors
    }
  end

  @doc """
  Build the type that this definition produces.
  E.g., `Option a` for `type Option a = ...`
  """
  def result_type(%__MODULE__{namespace: ns, name: name, params: params}) do
    type_name = ns <> "." <> name
    param_types = Enum.map(params, &Type.tvar/1)
    Type.tcon(type_name, param_types)
  end

  @doc """
  Build a scheme for a constructor.

  For `Some` in `type Option a = Some a | None`:
  - fields: [a]
  - result: Option a
  - scheme: ∀a. a -> Option a

  For `None`:
  - fields: []
  - result: Option a
  - scheme: ∀a. Option a
  """
  def constructor_scheme(%__MODULE__{} = typedef, %Constructor{fields: fields}) do
    result = result_type(typedef)

    type =
      case fields do
        [] ->
          result

        _ ->
          Type.tfun_multi(fields ++ [result])
      end

    Scheme.poly(typedef.params, type)
  end

  @doc "Get the qualified name as a list"
  def qualified_name(%__MODULE__{namespace: ns, name: name}) do
    String.split(ns, ".") ++ [name]
  end
end
