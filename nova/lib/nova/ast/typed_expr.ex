defmodule Nova.AST.TypedExpr do
  @moduledoc """
  Typed expression AST nodes.
  Each node carries its inferred type.
  """

  alias Nova.AST.Type

  @type t ::
          {:typed_var, String.t(), Type.t()}
          | {:typed_lit, literal(), Type.t()}
          | {:typed_lam, [String.t()], t(), Type.t()}
          | {:typed_app, t(), [t()], Type.t()}
          | {:typed_let, String.t(), t(), t(), Type.t()}
          | {:typed_if, t(), t(), t(), Type.t()}
          | {:typed_case, t(), [typed_clause()], Type.t()}
          | {:typed_qual, [String.t()], Type.t()}
          | {:typed_binop, atom(), t(), t(), Type.t()}

  @type literal :: integer() | String.t() | boolean()
  @type typed_clause :: {typed_pattern(), t()}
  @type typed_pattern ::
          {:pvar, String.t()}
          | {:plit, literal()}
          | {:pcon, String.t(), [typed_pattern()]}
          | :pwildcard

  @doc "Extract the type from a typed expression"
  def type_of({_, _, type}) when is_tuple(type) or is_atom(type), do: type
  def type_of({_, _, _, type}), do: type
  def type_of({_, _, _, _, type}), do: type
end
