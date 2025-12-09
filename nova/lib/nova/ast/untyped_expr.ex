defmodule Nova.AST.UntypedExpr do
  @moduledoc """
  Untyped expression AST nodes.
  These are the input to type inference.
  """

  @type t ::
          {:var, String.t()}
          | {:lit, literal()}
          | {:lam, [String.t()], t()}
          | {:app, t(), [t()]}
          | {:let, String.t(), t(), t()}
          | {:if, t(), t(), t()}
          | {:case, t(), [clause()]}
          | {:qual, [String.t()]}
          | {:binop, atom(), t(), t()}

  @type literal :: integer() | String.t() | boolean()
  @type clause :: {pattern(), t()}
  @type pattern ::
          {:pvar, String.t()}
          | {:plit, literal()}
          | {:pcon, String.t(), [pattern()]}
          | :pwildcard

  # Convenience constructors
  def var(name), do: {:var, name}
  def lit(value), do: {:lit, value}
  def lam(params, body), do: {:lam, params, body}
  def app(func, args), do: {:app, func, args}
  def let_(name, value, body), do: {:let, name, value, body}
  def if_(cond, then_, else_), do: {:if, cond, then_, else_}
  def case_(scrutinee, clauses), do: {:case, scrutinee, clauses}
  def qual(parts) when is_list(parts), do: {:qual, parts}
  def qual(dotted) when is_binary(dotted), do: {:qual, String.split(dotted, ".")}
  def binop(op, left, right), do: {:binop, op, left, right}

  # Pattern constructors
  def pvar(name), do: {:pvar, name}
  def plit(value), do: {:plit, value}
  def pcon(name, patterns), do: {:pcon, name, patterns}
  def pwildcard, do: :pwildcard

  # Clause constructor
  def clause(pattern, body), do: {pattern, body}

  @doc "Collect all qualified name references in an expression"
  def collect_qualified_refs(expr) do
    do_collect(expr, MapSet.new()) |> MapSet.to_list()
  end

  defp do_collect({:qual, parts}, acc), do: MapSet.put(acc, parts)
  defp do_collect({:var, _}, acc), do: acc
  defp do_collect({:lit, _}, acc), do: acc
  defp do_collect({:lam, _, body}, acc), do: do_collect(body, acc)
  defp do_collect({:app, func, args}, acc) do
    acc = do_collect(func, acc)
    Enum.reduce(args, acc, &do_collect/2)
  end
  defp do_collect({:let, _, value, body}, acc) do
    acc = do_collect(value, acc)
    do_collect(body, acc)
  end
  defp do_collect({:if, cond, then_, else_}, acc) do
    acc = do_collect(cond, acc)
    acc = do_collect(then_, acc)
    do_collect(else_, acc)
  end
  defp do_collect({:case, scrutinee, clauses}, acc) do
    acc = do_collect(scrutinee, acc)
    Enum.reduce(clauses, acc, fn {_pattern, body}, acc -> do_collect(body, acc) end)
  end
  defp do_collect({:binop, _, left, right}, acc) do
    acc = do_collect(left, acc)
    do_collect(right, acc)
  end
end
