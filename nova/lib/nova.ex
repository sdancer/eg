defmodule Nova do
  @moduledoc """
  Nova - A functional, statically-typed language targeting BEAM.

  This is the seed compiler written in Elixir that will be used
  to bootstrap the self-hosted Nova compiler.
  """

  alias Nova.Namespace.Service

  @doc "Initialize the Nova namespace service"
  defdelegate init(), to: Service

  @doc "Reset the namespace service"
  defdelegate reset(), to: Service

  @doc "Declare a function signature (for mutual recursion)"
  defdelegate declare_function(namespace, name, scheme), to: Service

  @doc "Define a previously declared function"
  defdelegate define_function(namespace, name, expr), to: Service

  @doc "Add a function (declare + define in one step)"
  defdelegate add_function(namespace, name, expr, annotation \\ nil), to: Service

  @doc "Add a type definition"
  defdelegate add_type(typedef), to: Service

  @doc "Lookup a value by qualified name"
  defdelegate lookup_value(qualified_name), to: Service

  @doc "Lookup a type by qualified name"
  defdelegate lookup_type(qualified_name), to: Service
end
