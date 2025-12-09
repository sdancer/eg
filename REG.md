# Nova Namespace Service Design

> Design document for the ETS-backed namespace service that stores typed definitions and performs typechecking on add.

## Overview

The namespace service is responsible for:

1. Storing typed definitions (functions, type constructors)
2. Accepting untyped definitions → typecheck → store
3. Providing lookups for qualified names during inference
4. Maintaining type environment for cross-namespace references

```
┌─────────────────────────────────────────────────────────────────┐
│                     Namespace Service                           │
├─────────────────────────────────────────────────────────────────┤
│  UntypedExpr ──► Typecheck ──► TypedExpr + Scheme ──► ETS      │
│                                                                 │
│  Lookups: Qualified names → Entry (for inference env building) │
└─────────────────────────────────────────────────────────────────┘
```

## Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Forward references | Not allowed | Simpler, catches errors early |
| Placeholder signatures | Allowed | Enables mutual recursion |
| Constructor registration | Automatic | Type definition auto-registers constructors as functions |
| Primitive types | Hardcoded | Bootstrap simplicity |
| Namespace creation | Implicit | Created on first add |

## Function Lifecycle

Functions support a two-phase approach to enable mutual recursion:

```
┌─────────────────────────────────────────────────────────────────┐
│  Function Lifecycle                                             │
├─────────────────────────────────────────────────────────────────┤
│  1. declare_function(ns, name, scheme)  → Placeholder (sig only)│
│  2. define_function(ns, name, expr)     → Full (sig + impl)     │
│                                                                 │
│  References must resolve to either placeholder OR full entry    │
└─────────────────────────────────────────────────────────────────┘
```

For simple non-recursive functions, `add_function` combines both steps.

## ETS Table Design

Two tables separate values from types:

```
┌──────────────────────────────────────┐
│  :nova_values                        │
│  ────────────────────────────────    │
│  Key:   {namespace, name}            │
│  Value: Entry.t()                    │
│                                      │
│  Examples:                           │
│  {"Nova.Math", "double"} →           │
│    Entry{scheme: ∀. Int -> Int, ...} │
│  {"Nova.Core", "Some"} →             │
│    Entry{scheme: ∀a. a -> Option a}  │
└──────────────────────────────────────┘

┌──────────────────────────────────────┐
│  :nova_types                         │
│  ────────────────────────────────    │
│  Key:   {namespace, name}            │
│  Value: TypeDef.t()                  │
│                                      │
│  Examples:                           │
│  {"Nova.Core", "Option"} →           │
│    TypeDef{params: ["a"], ...}       │
│  {"Nova.Core", "List"} →             │
│    TypeDef{params: ["a"], ...}       │
└──────────────────────────────────────┘
```

## Data Structures

### Entry (Value Storage)

```elixir
defmodule Nova.Namespace.Entry do
  @moduledoc """
  A value entry in the namespace. Can be:
  - Placeholder: signature declared, no implementation yet
  - Defined: signature + typed implementation
  - Constructor: auto-generated from type definition
  """
  
  @type status :: :placeholder | :defined | :constructor
  
  @type t :: %__MODULE__{
    name: String.t(),
    namespace: String.t(),
    scheme: Nova.AST.Scheme.t(),
    typed_expr: Nova.AST.TypedExpr.t() | nil,  # nil for placeholder/constructor
    status: status()
  }
  
  defstruct [:name, :namespace, :scheme, :typed_expr, :status]
end
```

### TypeDef (Type Storage)

```elixir
defmodule Nova.Namespace.TypeDef do
  @type t :: %__MODULE__{
    name: String.t(),
    namespace: String.t(),
    params: [String.t()],
    constructors: [Constructor.t()]
  }
  
  defstruct [:name, :namespace, :params, :constructors]
end

defmodule Nova.Namespace.Constructor do
  @type t :: %__MODULE__{
    name: String.t(),
    fields: [Nova.AST.Type.t()]
  }
  
  defstruct [:name, :fields]
end
```

## Service API

### Initialization

```elixir
@spec init() :: :ok
def init do
  Store.init()
  register_primitives()
  :ok
end
```

Primitives registered at init:
- `Nova.Primitive.Int` (0 params)
- `Nova.Primitive.String` (0 params)
- `Nova.Primitive.Bool` (0 params)
- `Nova.Primitive.List` (1 param: `a`)

### Function Declaration (Placeholder)

```elixir
@spec declare_function(String.t(), String.t(), Scheme.t()) 
  :: {:ok, Entry.t()} | {:error, term()}
def declare_function(namespace, name, scheme)
```

Creates a placeholder entry with signature only. Used for mutual recursion.

**Errors:**
- `{:already_declared, namespace, name}` - Name already exists

### Function Definition

```elixir
@spec define_function(String.t(), String.t(), UntypedExpr.t())
  :: {:ok, Entry.t()} | {:error, term()}
def define_function(namespace, name, expr)
```

Provides implementation for a previously declared placeholder.

**Flow:**
1. Get existing placeholder
2. Build type environment from referenced qualified names
3. Run inference on expression
4. Unify inferred type with declared scheme
5. Update entry with typed expression
6. Store in ETS

**Errors:**
- `{:not_declared, namespace, name}` - No placeholder exists
- `{:already_defined, namespace, name}` - Already has implementation
- `{:is_constructor, namespace, name}` - Cannot redefine constructor
- `{:undefined_reference, qualified_name}` - Referenced name not found
- Type inference/unification errors

### Combined Add (Convenience)

```elixir
@spec add_function(String.t(), String.t(), UntypedExpr.t(), Type.t() | nil)
  :: {:ok, Entry.t()} | {:error, term()}
def add_function(namespace, name, expr, annotation \\ nil)
```

For simple cases: declares and defines in one step.

- Without annotation: infer type, generalize, store
- With annotation: infer, unify with annotation, store

### Type Definition

```elixir
@spec add_type(TypeDef.t()) :: {:ok, TypeDef.t()} | {:error, term()}
def add_type(typedef)
```

Adds a type definition and auto-registers its constructors.

**Constructor Registration Example:**

```
type Option a = Some a | None
```

Automatically registers:
- `Some : ∀a. a -> Option a`
- `None : ∀a. Option a`

### Lookups

```elixir
@spec lookup_value([String.t()]) :: {:ok, Entry.t()} | {:error, :not_found}
def lookup_value(qualified_name)

@spec lookup_type([String.t()]) :: {:ok, TypeDef.t()} | {:error, :not_found}
def lookup_type(qualified_name)
```

Qualified names are lists: `["Nova", "Core", "Option", "Some"]`

## Typecheck-on-Add Flow

```
add_function("Nova.Math", "double", untyped_lam, Int -> Int)
                │
                ▼
    ┌───────────────────────┐
    │ Build Type Env        │ ◄── Query ETS for all referenced
    │ from namespace        │     qualified names in expr
    └───────────┬───────────┘
                │
                ▼
    ┌───────────────────────┐
    │ Infer.infer(env, expr)│ ◄── Algorithm W
    └───────────┬───────────┘
                │
                ▼
    ┌───────────────────────┐
    │ annotation provided?  │
    └───────────┬───────────┘
          yes   │   no
        ┌───────┴───────┐
        ▼               ▼
┌───────────────┐  ┌──────────────┐
│ Unify inferred│  │ Use inferred │
│ with annotated│  │ directly     │
└───────┬───────┘  └──────┬───────┘
        │                 │
        └────────┬────────┘
                 ▼
    ┌───────────────────────┐
    │ Generalize to Scheme  │ ◄── ∀ over free type vars
    └───────────┬───────────┘
                │
                ▼
    ┌───────────────────────┐
    │ Store in :nova_values │
    └───────────────────────┘
```

## Store Module (ETS Wrapper)

```elixir
defmodule Nova.Namespace.Store do
  @values_table :nova_values
  @types_table :nova_types

  # Initialization
  def init do
    :ets.new(@values_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@types_table, [:set, :named_table, :public, read_concurrency: true])
    :ok
  end

  # Values
  def put_value(%Entry{namespace: ns, name: name} = entry)
  def get_value(namespace, name)
  def delete_value(namespace, name)

  # Types
  def put_type(%TypeDef{namespace: ns, name: name} = typedef)
  def get_type(namespace, name)

  # Queries
  def all_values_in_namespace(namespace)
  def all_types_in_namespace(namespace)
end
```

## File Structure

```
lib/nova/namespace/
├── store.ex          # ETS operations
├── service.ex        # High-level API
├── entry.ex          # Entry struct
├── type_def.ex       # TypeDef + Constructor structs
└── primitives.ex     # Hardcoded Int, String, Bool, List

test/nova/namespace/
├── store_test.exs
├── service_test.exs
└── integration_test.exs
```

## Usage Examples

### Simple Function

```elixir
Nova.Namespace.Service.init()

# Add a simple function (infer type automatically)
Service.add_function("Nova.Math", "double",
  lam(["x"], binop(:mul, var("x"), lit(2))))
# => {:ok, %Entry{scheme: ∀. Int -> Int, status: :defined}}

# Add with explicit annotation
Service.add_function("Nova.Math", "identity",
  lam(["x"], var("x")),
  tfun(tvar("a"), tvar("a")))
# => {:ok, %Entry{scheme: ∀a. a -> a, status: :defined}}
```

### Mutual Recursion

```elixir
# Declare signatures first
Service.declare_function("Nova.Math", "isEven", scheme("Int -> Bool"))
Service.declare_function("Nova.Math", "isOdd", scheme("Int -> Bool"))

# Now define (both can reference each other)
Service.define_function("Nova.Math", "isEven", 
  lam(["n"], 
    if_(eq(var("n"), lit(0)), 
        lit(true), 
        app(qual("Nova.Math.isOdd"), [binop(:sub, var("n"), lit(1))]))))

Service.define_function("Nova.Math", "isOdd",
  lam(["n"], 
    if_(eq(var("n"), lit(0)),
        lit(false),
        app(qual("Nova.Math.isEven"), [binop(:sub, var("n"), lit(1))]))))
```

### Type Definition with Constructors

```elixir
Service.add_type(%TypeDef{
  namespace: "Nova.Core",
  name: "Option",
  params: ["a"],
  constructors: [
    %Constructor{name: "Some", fields: [tvar("a")]},
    %Constructor{name: "None", fields: []}
  ]
})

# Constructors are auto-registered:
Service.lookup_value(["Nova", "Core", "Some"])
# => {:ok, %Entry{scheme: ∀a. a -> Option a, status: :constructor}}

Service.lookup_value(["Nova", "Core", "None"])
# => {:ok, %Entry{scheme: ∀a. Option a, status: :constructor}}
```

### Using Registered Types

```elixir
# After Option is registered, use it in functions:
Service.add_function("Nova.Core", "map",
  lam(["f", "opt"],
    case_(var("opt"), [
      clause(pcon("Some", [pvar("x")]), 
             app(qual("Nova.Core.Some"), [app(var("f"), [var("x")])])),
      clause(pcon("None", []), 
             qual("Nova.Core.None"))
    ])))
# => {:ok, %Entry{scheme: ∀ab. (a -> b) -> Option a -> Option b}}
```

## Error Handling

All operations return `{:ok, result} | {:error, reason}`.

Common error types:

| Error | Meaning |
|-------|---------|
| `{:already_declared, ns, name}` | Name already exists in namespace |
| `{:already_defined, ns, name}` | Placeholder already has implementation |
| `{:not_declared, ns, name}` | Trying to define without declaration |
| `{:is_constructor, ns, name}` | Cannot redefine auto-registered constructor |
| `{:undefined_reference, qname}` | Qualified name not found during env building |
| `{:type_error, details}` | Inference or unification failure |

## Implementation Phases

| Phase | Focus | Dependencies |
|-------|-------|--------------|
| 1 | Store module | ETS basics |
| 2 | Entry/TypeDef structs | AST types |
| 3 | Primitives registration | Store |
| 4 | declare_function | Store, Entry |
| 5 | add_type + constructor registration | Store, TypeDef, Scheme building |
| 6 | build_env_for_expr | Store lookups, AST traversal |
| 7 | define_function | Inference integration |
| 8 | add_function | Combines declare + define |

## Future Considerations

- **Namespace isolation**: Currently global tables; may need per-compilation-unit isolation
- **Incremental recompilation**: Track dependencies between entries
- **Persistence**: Serialize namespace state for caching
- **Concurrent compilation**: Current ETS setup supports concurrent reads
