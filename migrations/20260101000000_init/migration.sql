-- CreateEnum
CREATE TYPE "TaskStatus" AS ENUM ('submitted', 'in_progress', 'completed', 'failed');

-- CreateTable
CREATE TABLE "task" (
    "id" UUID NOT NULL,
    "parent_id" UUID NOT NULL,
    "status" "TaskStatus" NOT NULL DEFAULT 'submitted',
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "task_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "task_parent_active_unique" ON "task"("parent_id") WHERE (status IN ('submitted', 'in_progress'));

-- CreateIndex
CREATE INDEX "task_parent_id_idx" ON "task"("parent_id");
