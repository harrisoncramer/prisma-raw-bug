# Prisma 7 — Infinite Migration Drift with `where: raw()` Using `IN` on Enums

`prisma migrate dev` repeatedly generates identical migrations when a `@@unique`
uses `where: raw()` with an `IN (...)` expression on an enum column. Each run
creates a new migration that drops and recreates the same index, and the cycle
never stops.

## The Bug

The schema defines a partial unique index using `where: raw()`:

```prisma
@@unique([parent_id], map: "task_parent_active_unique", where: raw("status IN ('submitted', 'in_progress')"))
```

The init migration creates the exact same index:

```sql
CREATE UNIQUE INDEX "task_parent_active_unique" ON "task"("parent_id")
  WHERE (status IN ('submitted', 'in_progress'));
```

After applying the init migration, `prisma migrate dev` detects a diff and wants
to create a new migration — which drops and recreates the identical index. This
repeats infinitely.

**Root cause**: PostgreSQL normalizes `IN ('a', 'b')` to
`= ANY (ARRAY['a'::"MyEnum", 'b'::"MyEnum"])` in its catalog. Prisma's diff
engine compares the raw SQL string from the schema against the normalized form
from the database and always sees a mismatch.

## Workaround

Rewrite the `IN` as negated conditions. For example, if the enum has 4 values
(`submitted`, `in_progress`, `completed`, `failed`), replace:

```prisma
where: raw("status IN ('submitted', 'in_progress')")
```

with:

```prisma
where: raw("status != 'completed' AND status != 'failed'")
```

PostgreSQL stores `!=` as `<>`, and Prisma's diff engine handles this correctly.

Alternatively, for simpler conditions (null checks, equality, boolean), use the
typed object syntax instead of `raw()`:

```prisma
where: { deleted_at: null }           // instead of raw("deleted_at IS NULL")
where: { status: "open" }             // instead of raw("status = 'open'")
where: { status: { not: "failed" } }  // instead of raw("status != 'failed'")
```

The typed syntax does not exhibit this bug, but it does not support `IN` or
comparison operators like `>`.

## Steps to Reproduce

1. Start PostgreSQL:

   ```
   docker compose up -d
   ```

2. Install dependencies:

   ```
   npm install
   ```

3. Apply the init migration:

   ```
   npx prisma migrate dev
   ```

   The init migration applies successfully, but Prisma immediately detects a
   diff and prompts to create a new migration. Accept it with any name.

4. Run migrate again:

   ```
   npx prisma migrate dev
   ```

   Prisma detects the same diff again and wants yet another migration. This
   repeats forever.

## Expected Behavior

After applying the init migration, `prisma migrate dev` should report
"Already in sync, no schema change or pending migration was found."

## Actual Behavior

Prisma always generates a migration containing:

```sql
DROP INDEX "task_parent_active_unique";
CREATE UNIQUE INDEX "task_parent_active_unique" ON "task"("parent_id")
  WHERE (status IN ('submitted', 'in_progress'));
```

This is identical to what the init migration already applied.

## Environment

- Prisma: 7.5.0
- PostgreSQL: 16
- Node.js: 22
- OS: macOS (also reproducible on Linux)
