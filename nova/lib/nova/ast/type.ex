defmodule Nova.AST.Type do
  @moduledoc """
  Type representations for Nova's type system.
  """

  @type t ::
          {:tvar, String.t()}
          | {:tcon, String.t(), [t()]}
          | {:tfun, t(), t()}

  @doc "Create a type variable"
  def tvar(name), do: {:tvar, name}

  @doc "Create a type constructor"
  def tcon(name, args \\ []), do: {:tcon, name, args}

  @doc "Create a function type"
  def tfun(from, to), do: {:tfun, from, to}

  @doc "Create a multi-argument function type"
  def tfun_multi([last]), do: last
  def tfun_multi([head | tail]), do: tfun(head, tfun_multi(tail))

  # Primitive type helpers
  def int, do: tcon("Int")
  def string, do: tcon("String")
  def bool, do: tcon("Bool")
  def list(elem_type), do: tcon("List", [elem_type])
  def option(elem_type), do: tcon("Option", [elem_type])
end
