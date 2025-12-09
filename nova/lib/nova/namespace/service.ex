defmodule Nova.Namespace.Service do
  @moduledoc """
  High-level API for the Nova namespace service.

  Responsible for:
  1. Storing typed definitions (functions, type constructors)
  2. Accepting untyped definitions → typecheck → store
  3. Providing lookups for qualified names during inference
  4. Maintaining type environment for cross-namespace references
  """

  alias Nova.Namespace.{Store, Entry, TypeDef, Constructor, Primitives}
  alias Nova.AST.{Scheme, Type, UntypedExpr}

  # ============================================================================
  # Initialization
  # ============================================================================

  @doc "Initialize the namespace service and register primitives"
  @spec init() :: :ok
  def init do
    Store.init()
    Primitives.register()
    :ok
  end

  @doc "Reset the namespace service (useful for testing)"
  @spec reset() :: :ok
  def reset do
    Store.reset()
    Primitives.register()
    :ok
  end

  # ============================================================================
  # Function Declaration (Placeholder for mutual recursion)
  # ============================================================================

  @doc """
  Declare a function with its signature only (no implementation).
  Used for mutual recursion - declare all signatures first, then define.

  Returns error if name already exists.
  """
  @spec declare_function(String.t(), String.t(), Scheme.t()) ::
          {:ok, Entry.t()} | {:error, term()}
  def declare_function(namespace, name, scheme) do
    if Store.value_exists?(namespace, name) do
      {:error, {:already_declared, namespace, name}}
    else
      entry = Entry.placeholder(namespace, name, scheme)
      Store.put_value(entry)
      {:ok, entry}
    end
  end

  # ============================================================================
  # Function Definition
  # ============================================================================

  @doc """
  Define a previously declared function with its implementation.
  The expression will be typechecked against the declared signature.

  Returns error if:
  - No placeholder exists
  - Already has implementation
  - Is a constructor (cannot redefine)
  - Type errors during inference
  """
  @spec define_function(String.t(), String.t(), UntypedExpr.t()) ::
          {:ok, Entry.t()} | {:error, term()}
  def define_function(namespace, name, expr) do
    case Store.get_value(namespace, name) do
      {:error, :not_found} ->
        {:error, {:not_declared, namespace, name}}

      {:ok, %Entry{status: :defined}} ->
        {:error, {:already_defined, namespace, name}}

      {:ok, %Entry{status: :constructor}} ->
        {:error, {:is_constructor, namespace, name}}

      {:ok, %Entry{status: :placeholder, scheme: _scheme} = entry} ->
        # Build type environment from referenced qualified names
        with {:ok, _env} <- build_env_for_expr(expr),
             # TODO: Run inference on expression
             # {:ok, typed_expr, inferred_type} <- Infer.infer(env, expr),
             # TODO: Unify inferred type with declared scheme
             # :ok <- unify_with_scheme(inferred_type, scheme),
             # For now, just mark as defined with a placeholder typed_expr
             typed_expr = {:typed_placeholder, expr} do
          updated_entry = %Entry{entry | typed_expr: typed_expr, status: :defined}
          Store.put_value(updated_entry)
          {:ok, updated_entry}
        end
    end
  end

  # ============================================================================
  # Combined Add (Convenience)
  # ============================================================================

  @doc """
  Add a function in one step (declare + define).
  For simple non-recursive functions.

  - Without annotation: infer type, generalize, store
  - With annotation: infer, unify with annotation, store
  """
  @spec add_function(String.t(), String.t(), UntypedExpr.t(), Type.t() | nil) ::
          {:ok, Entry.t()} | {:error, term()}
  def add_function(namespace, name, expr, annotation \\ nil) do
    if Store.value_exists?(namespace, name) do
      {:error, {:already_declared, namespace, name}}
    else
      # Build type environment from referenced qualified names
      with {:ok, _env} <- build_env_for_expr(expr) do
        # TODO: Run inference on expression
        # {:ok, typed_expr, inferred_type} <- Infer.infer(env, expr),

        # TODO: If annotation provided, unify with inferred type
        # final_type = if annotation, do: unify(inferred_type, annotation), else: inferred_type

        # TODO: Generalize to scheme
        # scheme = Scheme.generalize(final_type, env_free_vars)

        # For now, create a placeholder scheme based on annotation or a generic one
        scheme =
          if annotation do
            Scheme.generalize(annotation)
          else
            # Placeholder: identity-like scheme
            Scheme.poly(["a"], Type.tfun(Type.tvar("a"), Type.tvar("a")))
          end

        typed_expr = {:typed_placeholder, expr}
        entry = Entry.defined(namespace, name, scheme, typed_expr)
        Store.put_value(entry)
        {:ok, entry}
      end
    end
  end

  # ============================================================================
  # Type Definition
  # ============================================================================

  @doc """
  Add a type definition and auto-register its constructors.

  For `type Option a = Some a | None`, registers:
  - Type: Option in Nova.Core
  - Constructor Some: ∀a. a -> Option a
  - Constructor None: ∀a. Option a
  """
  @spec add_type(TypeDef.t()) :: {:ok, TypeDef.t()} | {:error, term()}
  def add_type(%TypeDef{namespace: ns, name: name} = typedef) do
    if Store.type_exists?(ns, name) do
      {:error, {:type_already_exists, ns, name}}
    else
      # Store the type definition
      Store.put_type(typedef)

      # Register all constructors as value entries
      for constructor <- typedef.constructors do
        register_constructor(typedef, constructor)
      end

      {:ok, typedef}
    end
  end

  defp register_constructor(typedef, %Constructor{name: name} = constructor) do
    scheme = TypeDef.constructor_scheme(typedef, constructor)
    entry = Entry.constructor(typedef.namespace, name, scheme)
    Store.put_value(entry)
  end

  # ============================================================================
  # Lookups
  # ============================================================================

  @doc "Lookup a value by qualified name (list of strings)"
  @spec lookup_value([String.t()]) :: {:ok, Entry.t()} | {:error, :not_found}
  def lookup_value(qualified_name), do: Store.lookup_value(qualified_name)

  @doc "Lookup a type by qualified name (list of strings)"
  @spec lookup_type([String.t()]) :: {:ok, TypeDef.t()} | {:error, :not_found}
  def lookup_type(qualified_name), do: Store.lookup_type(qualified_name)

  @doc "Get a value entry by namespace and name"
  @spec get_value(String.t(), String.t()) :: {:ok, Entry.t()} | {:error, :not_found}
  def get_value(namespace, name), do: Store.get_value(namespace, name)

  @doc "Get a type definition by namespace and name"
  @spec get_type(String.t(), String.t()) :: {:ok, TypeDef.t()} | {:error, :not_found}
  def get_type(namespace, name), do: Store.get_type(namespace, name)

  # ============================================================================
  # Environment Building
  # ============================================================================

  @doc """
  Build a type environment for an expression by collecting all
  qualified name references and looking them up in the namespace.
  """
  @spec build_env_for_expr(UntypedExpr.t()) :: {:ok, map()} | {:error, term()}
  def build_env_for_expr(expr) do
    qualified_refs = UntypedExpr.collect_qualified_refs(expr)

    Enum.reduce_while(qualified_refs, {:ok, %{}}, fn qname, {:ok, env} ->
      case Store.lookup_value(qname) do
        {:ok, entry} ->
          key = Enum.join(qname, ".")
          {:cont, {:ok, Map.put(env, key, entry.scheme)}}

        {:error, :not_found} ->
          {:halt, {:error, {:undefined_reference, qname}}}
      end
    end)
  end
end
