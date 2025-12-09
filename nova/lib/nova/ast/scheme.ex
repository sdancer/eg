defmodule Nova.AST.Scheme do
  @moduledoc """
  Type schemes for polymorphic types.
  A scheme wraps a type with universally quantified type variables.

  Example: ∀a. a -> a
  """

  alias Nova.AST.Type

  @type t :: %__MODULE__{
          forall: [String.t()],
          type: Type.t()
        }

  defstruct [:forall, :type]

  @doc "Create a monomorphic scheme (no quantified variables)"
  def mono(type), do: %__MODULE__{forall: [], type: type}

  @doc "Create a polymorphic scheme"
  def poly(vars, type), do: %__MODULE__{forall: vars, type: type}

  @doc """
  Generalize a type by quantifying over free type variables
  not present in the environment.
  """
  def generalize(type, env_free_vars \\ MapSet.new()) do
    type_free = free_vars(type)
    quantified = MapSet.difference(type_free, env_free_vars) |> MapSet.to_list() |> Enum.sort()
    %__MODULE__{forall: quantified, type: type}
  end

  @doc "Get free type variables in a type"
  def free_vars({:tvar, name}), do: MapSet.new([name])
  def free_vars({:tcon, _name, args}), do: Enum.reduce(args, MapSet.new(), &MapSet.union(free_vars(&1), &2))
  def free_vars({:tfun, from, to}), do: MapSet.union(free_vars(from), free_vars(to))

  @doc """
  Instantiate a scheme with fresh type variables.
  Returns the instantiated type and the substitution used.
  """
  def instantiate(%__MODULE__{forall: vars, type: type}, fresh_var_fn) do
    subst = Map.new(vars, fn var -> {var, fresh_var_fn.()} end)
    {apply_subst(type, subst), subst}
  end

  defp apply_subst({:tvar, name}, subst), do: Map.get(subst, name, {:tvar, name})
  defp apply_subst({:tcon, name, args}, subst), do: {:tcon, name, Enum.map(args, &apply_subst(&1, subst))}
  defp apply_subst({:tfun, from, to}, subst), do: {:tfun, apply_subst(from, subst), apply_subst(to, subst)}
end
