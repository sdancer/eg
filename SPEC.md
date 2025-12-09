# Nova Compiler: Design Discussion Summary

> Summary of all design decisions made during initial project planning

## Project Goal

Build a bootstrapped, functional, statically-typed language targeting BEAM (Erlang VM) for **automated development** workflows.

## Bootstrap Strategy

```
Phase 0 (Seed)     → Phase 1 (Self-compile)  → Phase 2 (Self-host)
Elixir compiles      Nova compiles Nova        Seed discarded
hand-written AST     (compiled by seed)        Nova compiles Nova
```

**Key decision**: Skip parser/lexer initially. Seed compiler takes AST directly as Elixir structs.

## Language Name

Working name: **Nova**

## Core Design Decisions

### 1. Namespace Model (not modules)

Everything is accessible by default within namespaces. No visibility modifiers during development.

```
namespace Nova.Compiler.AST

-- All definitions accessible to other namespaces
type Expr = ...
parse source = ...
```

### 2. Version 0: Fully Qualified Names Only

**No imports for v0.** All references are either:
- **Local**: lambda params, let bindings (`x`, `f`)
- **Qualified**: everything else (`Nova.Core.Option.Some`)

```
-- v0 style: explicit everything
result = Nova.Core.Option.map Nova.Math.double (Nova.Core.Option.Some 21)
```

**Rationale**: Trivial resolution. No ambiguity. Import system deferred to post-bootstrap.

### 3. Type System: Optional Annotations, Strict Checking

- **Annotations optional**: Never required, compiler infers all types
- **Checking strict**: Everything must typecheck, no escape hatches
- **Annotations are assertions**: If provided, must unify with inferred type
- **Algorithm W**: Hindley-Milner with full inference

```
-- No annotation: inferred
id x = x                    -- infers: a -> a

-- With annotation: checked against inference
id : a -> a
id x = x                    -- OK: matches

-- Wrong annotation: compile error
wrong : Int -> String
wrong x = x + 1             -- ERROR: cannot unify
```

### 4. Two ASTs: Untyped (Input) → Typed (Stored)

**UntypedExpr**: What the compiler receives
- Optional type annotations (`ann: Type | nil`)
- From parser (future) or hand-written (v0)

**TypedExpr**: What gets stored in namespace DB
- Every node carries its type
- No optionals, fully resolved
- Ready for Core Erlang emission

```
┌──────────────────┐          ┌──────────────────┐
│   Untyped AST    │  infer   │    Typed AST     │
│   (source/input) │ ───────▶ │   (namespace DB) │
│                  │          │                  │
│ - Optional types │          │ - All types known│
│ - From parser    │          │ - Fully resolved │
│ - From codegen   │          │ - Ready for emit │
└──────────────────┘          └──────────────────┘
```

### 5. Primitive Types (v0)

Minimal set for bootstrap:
- **Int**: Arbitrary precision (BEAM bignum)
- **String**: UTF-8 binary
- **Bool**: True/False (atoms)
- **List**: Polymorphic list

**Explicitly excluded from v0**: Float (add post-bootstrap if needed)

### 6. Reference Types

```
Ref
  = Local Name               -- x (lambda param, let binding)
  | Qualified QualifiedName  -- Nova.Core.Option.Some

QualifiedName = List String  -- ["Nova", "Core", "Option", "Some"]
```

### 7. Compilation Target

**Core Erlang** (not raw BEAM bytecode)
- Well-defined semantics
- Pattern match compilation handled by BEAM
- Good error messages from Erlang compiler

```
TypedExpr → Core Erlang → compile:forms/2 → .beam
```

## Implementation Decisions

### Language: Elixir

Seed compiler written in Elixir (not Erlang as initially considered).

### Development Approach: Test-Driven

**Non-negotiable**: Tests first, then implementation.

1. Write tests that define expected behavior
2. Run tests (they fail)
3. Implement until tests pass
4. Refactor with confidence

### Project Structure

```
lib/nova/
├── ast/
│   ├── untyped.ex       # UntypedExpr, Pattern, etc.
│   ├── typed.ex         # TypedExpr, TypedPattern, etc.
│   ├── type.ex          # Type, Scheme
│   ├── literal.ex       # LitInt, LitString, LitAtom
│   └── op.ex            # Binary operators
├── namespace.ex         # Namespace struct and DB
├── infer/
│   ├── infer.ex         # Algorithm W entry point
│   ├── env.ex           # Type environment
│   ├── unify.ex         # Unification
│   └── subst.ex         # Substitution
├── core/
│   └── emit.ex          # TypedExpr → Core Erlang
└── nova.ex              # Driver

test/nova/               # Mirrors lib/ structure
├── ast/
├── infer/
├── core/
└── integration/
```

### Conventions

- Structs with `@type t` for all AST nodes
- `{:ok, result} | {:error, reason}` (no exceptions for type errors)
- Pattern matching in function heads
- `with` chains for error propagation

## AST Summary

### Untyped Expressions (Input)

```
UntypedExpr
  = Lit Literal
  | Var Ref
  | Lam (List Name) UntypedExpr
  | App UntypedExpr (List UntypedExpr)
  | Let (List UntypedBinding) UntypedExpr
  | Case UntypedExpr (List UntypedClause)
  | Tuple (List UntypedExpr)
  | List (List UntypedExpr)
  | BinOp Op UntypedExpr UntypedExpr
  | If UntypedExpr UntypedExpr UntypedExpr
  | Ann UntypedExpr Type
```

### Typed Expressions (Stored)

```
TypedExpr
  = Lit Literal Type
  | Var Ref Type
  | Lam (List (Name, Type)) TypedExpr Type
  | App TypedExpr (List TypedExpr) Type
  | Let (List TypedBinding) TypedExpr Type
  | Case TypedExpr (List TypedClause) Type
  | Tuple (List TypedExpr) Type
  | List (List TypedExpr) Type
  | BinOp Op TypedExpr TypedExpr Type
  | If TypedExpr TypedExpr TypedExpr Type
```

### Types

```
Type
  = TVar Name                    -- type variable (a, b)
  | TCon QualifiedName           -- type constructor (Nova.Core.Int)
  | TApp Type Type               -- application (List Int)
  | TFun Type Type               -- function (a -> b)
  | TTuple (List Type)           -- tuple ((Int, String))
  | TRecord (List (Name, Type))  -- record ({ x: Int })

Scheme = Forall (List Name) Type -- polymorphic (∀a. a -> a)
```

## Implementation Phases

| Phase | Focus | Test | Implement |
|-------|-------|------|-----------|
| 1 | AST Foundation | Struct construction, pattern matching | `lib/nova/ast/` |
| 2 | Type Representation | Type construction, equality | `lib/nova/ast/type.ex` |
| 3 | Unification | Vars, constructors, functions, occurs check | `lib/nova/infer/unify.ex` |
| 4 | Substitution | Apply subst to types and exprs | `lib/nova/infer/subst.ex` |
| 5 | Inference | Each expression form | `lib/nova/infer/infer.ex` |
| 6 | Core Erlang | Each TypedExpr → Core Erlang | `lib/nova/core/emit.ex` |
| 7 | Integration | Full pipeline → .beam → execute | Driver |

## Deferred Decisions (Post-v0)

- Import syntax and resolution
- Module aliasing
- Effect system for BEAM processes
- FFI syntax for Erlang interop
- Build system / package management
- REPL
- IDE tooling protocol
- Float type
- Row polymorphism for records
- Type classes / constraints

## Key Artifacts

1. **nova-lang-spec.md**: Full language specification with AST definitions
2. **claude.md**: Project guide for implementation with TDD workflow

## Next Steps

 Write Phase 1 tests (AST struct construction)
 Implement AST structs to pass tests
 Continue through phases with TDD
