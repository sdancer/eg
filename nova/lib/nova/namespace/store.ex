defmodule Nova.Namespace.Store do
  @moduledoc """
  ETS-backed storage for namespace entries.

  Two tables separate values from types:
  - :nova_values - stores Entry structs (functions, constructors)
  - :nova_types - stores TypeDef structs (type definitions)

  Keys are {namespace, name} tuples.
  """

  alias Nova.Namespace.{Entry, TypeDef}

  @values_table :nova_values
  @types_table :nova_types

  # ============================================================================
  # Initialization
  # ============================================================================

  @doc "Initialize the ETS tables. Safe to call multiple times."
  def init do
    create_table_if_not_exists(@values_table)
    create_table_if_not_exists(@types_table)
    :ok
  end

  defp create_table_if_not_exists(name) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, [:set, :named_table, :public, read_concurrency: true])

      _ref ->
        :ok
    end
  end

  @doc "Clear all entries (useful for testing)"
  def reset do
    if :ets.whereis(@values_table) != :undefined, do: :ets.delete_all_objects(@values_table)
    if :ets.whereis(@types_table) != :undefined, do: :ets.delete_all_objects(@types_table)
    :ok
  end

  # ============================================================================
  # Values (Entry)
  # ============================================================================

  @doc "Store a value entry"
  @spec put_value(Entry.t()) :: :ok
  def put_value(%Entry{namespace: ns, name: name} = entry) do
    :ets.insert(@values_table, {{ns, name}, entry})
    :ok
  end

  @doc "Get a value entry by namespace and name"
  @spec get_value(String.t(), String.t()) :: {:ok, Entry.t()} | {:error, :not_found}
  def get_value(namespace, name) do
    case :ets.lookup(@values_table, {namespace, name}) do
      [{_key, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc "Check if a value exists"
  @spec value_exists?(String.t(), String.t()) :: boolean()
  def value_exists?(namespace, name) do
    :ets.member(@values_table, {namespace, name})
  end

  @doc "Delete a value entry"
  @spec delete_value(String.t(), String.t()) :: :ok
  def delete_value(namespace, name) do
    :ets.delete(@values_table, {namespace, name})
    :ok
  end

  @doc "Get all values in a namespace"
  @spec all_values_in_namespace(String.t()) :: [Entry.t()]
  def all_values_in_namespace(namespace) do
    match_spec = [{{{namespace, :_}, :"$1"}, [], [:"$1"]}]
    :ets.select(@values_table, match_spec)
  end

  @doc "Get all values across all namespaces"
  @spec all_values() :: [Entry.t()]
  def all_values do
    :ets.tab2list(@values_table) |> Enum.map(fn {_key, entry} -> entry end)
  end

  # ============================================================================
  # Types (TypeDef)
  # ============================================================================

  @doc "Store a type definition"
  @spec put_type(TypeDef.t()) :: :ok
  def put_type(%TypeDef{namespace: ns, name: name} = typedef) do
    :ets.insert(@types_table, {{ns, name}, typedef})
    :ok
  end

  @doc "Get a type definition by namespace and name"
  @spec get_type(String.t(), String.t()) :: {:ok, TypeDef.t()} | {:error, :not_found}
  def get_type(namespace, name) do
    case :ets.lookup(@types_table, {namespace, name}) do
      [{_key, typedef}] -> {:ok, typedef}
      [] -> {:error, :not_found}
    end
  end

  @doc "Check if a type exists"
  @spec type_exists?(String.t(), String.t()) :: boolean()
  def type_exists?(namespace, name) do
    :ets.member(@types_table, {namespace, name})
  end

  @doc "Delete a type definition"
  @spec delete_type(String.t(), String.t()) :: :ok
  def delete_type(namespace, name) do
    :ets.delete(@types_table, {namespace, name})
    :ok
  end

  @doc "Get all types in a namespace"
  @spec all_types_in_namespace(String.t()) :: [TypeDef.t()]
  def all_types_in_namespace(namespace) do
    match_spec = [{{{namespace, :_}, :"$1"}, [], [:"$1"]}]
    :ets.select(@types_table, match_spec)
  end

  @doc "Get all types across all namespaces"
  @spec all_types() :: [TypeDef.t()]
  def all_types do
    :ets.tab2list(@types_table) |> Enum.map(fn {_key, typedef} -> typedef end)
  end

  # ============================================================================
  # Lookup by Qualified Name
  # ============================================================================

  @doc """
  Lookup a value by qualified name (list of strings).

  Example: ["Nova", "Core", "Option", "Some"] -> looks up "Some" in "Nova.Core.Option"
  """
  @spec lookup_value([String.t()]) :: {:ok, Entry.t()} | {:error, :not_found}
  def lookup_value(qualified_name) when is_list(qualified_name) and length(qualified_name) >= 1 do
    {namespace_parts, [name]} = Enum.split(qualified_name, -1)
    namespace = Enum.join(namespace_parts, ".")
    get_value(namespace, name)
  end

  @doc """
  Lookup a type by qualified name (list of strings).

  Example: ["Nova", "Core", "Option"] -> looks up "Option" in "Nova.Core"
  """
  @spec lookup_type([String.t()]) :: {:ok, TypeDef.t()} | {:error, :not_found}
  def lookup_type(qualified_name) when is_list(qualified_name) and length(qualified_name) >= 1 do
    {namespace_parts, [name]} = Enum.split(qualified_name, -1)
    namespace = Enum.join(namespace_parts, ".")
    get_type(namespace, name)
  end
end
