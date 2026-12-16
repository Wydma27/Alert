-- Alert Szkolny – pusta baza danych (PostgreSQL 14+).
-- Wygenerowane przez `npm run db:schema` z apps/api/prisma/migrations – nie edytuj ręcznie.
-- Wgraj do NOWEJ, pustej bazy: psql -d alert -f baza/schemat.sql

BEGIN;

CREATE TABLE "_prisma_migrations" (
    "id"                    VARCHAR(36) PRIMARY KEY NOT NULL,
    "checksum"              VARCHAR(64) NOT NULL,
    "finished_at"           TIMESTAMPTZ,
    "migration_name"        VARCHAR(255) NOT NULL,
    "logs"                  TEXT,
    "rolled_back_at"        TIMESTAMPTZ,
    "started_at"            TIMESTAMPTZ NOT NULL DEFAULT now(),
    "applied_steps_count"   INTEGER NOT NULL DEFAULT 0
);

-- ===== Migracja 20261019120000_init =====
-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "Role" AS ENUM ('ADMIN', 'DYREKCJA', 'NAUCZYCIEL');

-- CreateTable
CREATE TABLE "school" (
    "id" INTEGER NOT NULL DEFAULT 1,
    "name" TEXT NOT NULL,
    "sms_name" TEXT NOT NULL,
    "address" TEXT NOT NULL,
    "contact_phone" TEXT NOT NULL,
    "sender_name" TEXT NOT NULL,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "school_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "users" (
    "id" SERIAL NOT NULL,
    "email" TEXT NOT NULL,
    "full_name" TEXT NOT NULL,
    "role" "Role" NOT NULL,
    "password_hash" TEXT NOT NULL,
    "totp_secret_enc" TEXT,
    "totp_pending_enc" TEXT,
    "totp_last_step" INTEGER,
    "launch_pin_hash" TEXT,
    "phone_enc" TEXT,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "failed_logins" INTEGER NOT NULL DEFAULT 0,
    "locked_until" TIMESTAMPTZ(3),
    "last_login_at" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sessions" (
    "id" TEXT NOT NULL,
    "user_id" INTEGER NOT NULL,
    "mfa_ok" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "last_seen_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "ip" TEXT,
    "user_agent" TEXT,

    CONSTRAINT "sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_recovery_codes" (
    "id" SERIAL NOT NULL,
    "user_id" INTEGER NOT NULL,
    "code_hash" TEXT NOT NULL,
    "used_at" TIMESTAMPTZ(3),

    CONSTRAINT "user_recovery_codes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "assembly_points" (
    "id" SERIAL NOT NULL,
    "name" TEXT NOT NULL,
    "address" TEXT NOT NULL,
    "map_url" TEXT,
    "notes" TEXT,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "assembly_points_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "classes" (
    "id" SERIAL NOT NULL,
    "name" TEXT NOT NULL,
    "default_assembly_point_id" INTEGER,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "classes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "students" (
    "id" SERIAL NOT NULL,
    "class_id" INTEGER NOT NULL,
    "first_name" TEXT NOT NULL,
    "last_name" TEXT NOT NULL,
    "external_id" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "students_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "guardians" (
    "id" SERIAL NOT NULL,
    "display_name" TEXT,
    "phone_enc" TEXT NOT NULL,
    "phone_hmac" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "guardians_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "student_guardians" (
    "student_id" INTEGER NOT NULL,
    "guardian_id" INTEGER NOT NULL,
    "priority" INTEGER NOT NULL DEFAULT 1,
    "receives_alerts" BOOLEAN NOT NULL DEFAULT true,
    "can_pick_up" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "student_guardians_pkey" PRIMARY KEY ("student_id","guardian_id")
);

-- CreateTable
CREATE TABLE "import_jobs" (
    "id" SERIAL NOT NULL,
    "user_id" INTEGER,
    "filename" TEXT NOT NULL,
    "status" TEXT NOT NULL,
    "summary" JSONB NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "import_jobs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audit_log" (
    "id" BIGSERIAL NOT NULL,
    "at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "user_id" INTEGER,
    "ip" TEXT,
    "action" TEXT NOT NULL,
    "entity" TEXT,
    "entity_id" TEXT,
    "details" JSONB NOT NULL DEFAULT '{}',
    "prev_hash" TEXT,
    "hash" TEXT NOT NULL DEFAULT '',

    CONSTRAINT "audit_log_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE INDEX "sessions_user_id_idx" ON "sessions"("user_id");

-- CreateIndex
CREATE INDEX "user_recovery_codes_user_id_idx" ON "user_recovery_codes"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "classes_name_key" ON "classes"("name");

-- CreateIndex
CREATE UNIQUE INDEX "students_external_id_key" ON "students"("external_id");

-- CreateIndex
CREATE INDEX "students_class_id_idx" ON "students"("class_id");

-- CreateIndex
CREATE INDEX "students_last_name_first_name_idx" ON "students"("last_name", "first_name");

-- CreateIndex
CREATE UNIQUE INDEX "guardians_phone_hmac_key" ON "guardians"("phone_hmac");

-- CreateIndex
CREATE INDEX "student_guardians_guardian_id_idx" ON "student_guardians"("guardian_id");

-- CreateIndex
CREATE INDEX "audit_log_at_idx" ON "audit_log"("at");

-- CreateIndex
CREATE INDEX "audit_log_user_id_idx" ON "audit_log"("user_id");

-- CreateIndex
CREATE INDEX "audit_log_action_idx" ON "audit_log"("action");

-- AddForeignKey
ALTER TABLE "sessions" ADD CONSTRAINT "sessions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_recovery_codes" ADD CONSTRAINT "user_recovery_codes_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "classes" ADD CONSTRAINT "classes_default_assembly_point_id_fkey" FOREIGN KEY ("default_assembly_point_id") REFERENCES "assembly_points"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "students" ADD CONSTRAINT "students_class_id_fkey" FOREIGN KEY ("class_id") REFERENCES "classes"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "student_guardians" ADD CONSTRAINT "student_guardians_student_id_fkey" FOREIGN KEY ("student_id") REFERENCES "students"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "student_guardians" ADD CONSTRAINT "student_guardians_guardian_id_fkey" FOREIGN KEY ("guardian_id") REFERENCES "guardians"("id") ON DELETE CASCADE ON UPDATE CASCADE;


-- =====================================================================
-- Ręczne uzupełnienia (nie generuje ich Prisma)
-- =====================================================================

-- Jedna szkoła na instalację.
ALTER TABLE "school" ADD CONSTRAINT "school_single_row" CHECK ("id" = 1);

-- Hash wpisu audytu: łączy hash poprzedniego wpisu z treścią bieżącego.
-- Ta sama funkcja służy do zapisu (trigger) i do weryfikacji (npm run audit:verify).
CREATE OR REPLACE FUNCTION audit_log_compute_hash(
  p_prev text, p_id bigint, p_at timestamptz, p_user_id integer, p_ip text,
  p_action text, p_entity text, p_entity_id text, p_details jsonb
) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT encode(sha256(convert_to(
    coalesce(p_prev, '') || '|' || p_id::text || '|' ||
    to_char(p_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' ||
    coalesce(p_user_id::text, '') || '|' || coalesce(p_ip, '') || '|' || p_action || '|' ||
    coalesce(p_entity, '') || '|' || coalesce(p_entity_id, '') || '|' || coalesce(p_details::text, 'null'),
  'UTF8')), 'hex')
$$;

-- Przy zapisie: blokada (serializacja łańcucha), id nadawane pod blokadą,
-- żeby kolejność id odpowiadała kolejności w łańcuchu.
CREATE OR REPLACE FUNCTION audit_log_before_insert() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  v_prev text;
BEGIN
  PERFORM pg_advisory_xact_lock(7274727);
  NEW.id := nextval('audit_log_id_seq');
  IF NEW.at IS NULL THEN
    NEW.at := now();
  END IF;
  SELECT hash INTO v_prev FROM audit_log ORDER BY id DESC LIMIT 1;
  NEW.prev_hash := v_prev;
  NEW.hash := audit_log_compute_hash(v_prev, NEW.id, NEW.at, NEW.user_id, NEW.ip,
                                     NEW.action, NEW.entity, NEW.entity_id, NEW.details);
  RETURN NEW;
END $$;

CREATE TRIGGER audit_log_chain BEFORE INSERT ON "audit_log"
  FOR EACH ROW EXECUTE FUNCTION audit_log_before_insert();

-- Dziennik tylko do zapisu.
CREATE OR REPLACE FUNCTION audit_log_block_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'audit_log jest tylko do zapisu';
END $$;

CREATE TRIGGER audit_log_no_update_delete BEFORE UPDATE OR DELETE ON "audit_log"
  FOR EACH ROW EXECUTE FUNCTION audit_log_block_change();
CREATE TRIGGER audit_log_no_truncate BEFORE TRUNCATE ON "audit_log"
  FOR EACH STATEMENT EXECUTE FUNCTION audit_log_block_change();

INSERT INTO "_prisma_migrations" ("id", "checksum", "finished_at", "migration_name", "started_at", "applied_steps_count") VALUES ('0167f39e-ebc6-a247-548a-50788b15030d', '3e87ae461e7836f7ae0c68c60b9b053b4c0aa873f52e3e4961e3b99fe11a8893', now(), '20261019120000_init', now(), 1);

-- ===== Migracja 20261019130000_test_numbers =====
-- CreateTable
CREATE TABLE "test_numbers" (
    "id" SERIAL NOT NULL,
    "label" TEXT NOT NULL,
    "phone_enc" TEXT NOT NULL,
    "phone_hmac" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "test_numbers_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "test_numbers_phone_hmac_key" ON "test_numbers"("phone_hmac");

INSERT INTO "_prisma_migrations" ("id", "checksum", "finished_at", "migration_name", "started_at", "applied_steps_count") VALUES ('f3d1f6ce-78ff-0fb5-9a97-5cd33699dbe8', '81d367b492202b2eeb369b58582decd115299fad75438efff9c8368d2bf996da', now(), '20261019130000_test_numbers', now(), 1);

-- ===== Migracja 20261019140000_alerts =====
-- CreateEnum
CREATE TYPE "MessageKind" AS ENUM ('START', 'UPDATE', 'CANCEL', 'CONFIRM', 'PICKUP');

-- CreateEnum
CREATE TYPE "AlertMode" AS ENUM ('REAL', 'DRILL');

-- CreateEnum
CREATE TYPE "AlertStatus" AS ENUM ('ACTIVE', 'CLOSED');

-- CreateEnum
CREATE TYPE "AlertScope" AS ENUM ('SCHOOL', 'CLASSES', 'STUDENTS');

-- CreateEnum
CREATE TYPE "Attendance" AS ENUM ('UNKNOWN', 'PRESENT', 'ABSENT_TODAY', 'MISSING', 'PICKED_UP');

-- CreateEnum
CREATE TYPE "DeliveryStatus" AS ENUM ('QUEUED', 'SENDING', 'SENT', 'DELIVERED', 'UNDELIVERED', 'FAILED');

-- CreateEnum
CREATE TYPE "CallResult" AS ENUM ('REACHED', 'NO_ANSWER', 'WRONG_NUMBER');

-- AlterTable
ALTER TABLE "users" ADD COLUMN     "pin_failed" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN     "pin_locked_until" TIMESTAMPTZ(3);

-- CreateTable
CREATE TABLE "event_types" (
    "id" SERIAL NOT NULL,
    "label" TEXT NOT NULL,
    "sms_label" TEXT NOT NULL,
    "sort_order" INTEGER NOT NULL DEFAULT 0,
    "active" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "event_types_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sms_templates" (
    "kind" "MessageKind" NOT NULL,
    "body" TEXT NOT NULL,
    "strip_diacritics" BOOLEAN NOT NULL DEFAULT true,
    "version" INTEGER NOT NULL DEFAULT 1,
    "updated_by_id" INTEGER,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "sms_templates_pkey" PRIMARY KEY ("kind")
);

-- CreateTable
CREATE TABLE "alerts" (
    "id" SERIAL NOT NULL,
    "mode" "AlertMode" NOT NULL,
    "status" "AlertStatus" NOT NULL DEFAULT 'ACTIVE',
    "event_type_id" INTEGER,
    "event_label" TEXT NOT NULL,
    "event_sms_label" TEXT NOT NULL,
    "pickup_instruction" TEXT NOT NULL,
    "scope" "AlertScope" NOT NULL,
    "send_confirmations" BOOLEAN NOT NULL DEFAULT true,
    "idempotency_key" TEXT NOT NULL,
    "started_by_id" INTEGER NOT NULL,
    "started_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "closed_by_id" INTEGER,
    "closed_at" TIMESTAMPTZ(3),
    "purged_at" TIMESTAMPTZ(3),

    CONSTRAINT "alerts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "alert_classes" (
    "id" SERIAL NOT NULL,
    "alert_id" INTEGER NOT NULL,
    "class_id" INTEGER,
    "class_name" TEXT NOT NULL,
    "assembly_point_id" INTEGER,
    "point_name" TEXT NOT NULL,
    "point_address" TEXT NOT NULL,

    CONSTRAINT "alert_classes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "alert_students" (
    "id" SERIAL NOT NULL,
    "alert_id" INTEGER NOT NULL,
    "alert_class_id" INTEGER NOT NULL,
    "student_id" INTEGER,
    "first_name" TEXT NOT NULL,
    "last_name" TEXT NOT NULL,
    "attendance" "Attendance" NOT NULL DEFAULT 'UNKNOWN',
    "attendance_at" TIMESTAMPTZ(3),
    "attendance_by_id" INTEGER,
    "client_updated_at" TIMESTAMPTZ(3),
    "picked_up_by_guardian_id" INTEGER,
    "picked_up_by_name" TEXT,

    CONSTRAINT "alert_students_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "alert_messages" (
    "id" SERIAL NOT NULL,
    "alert_id" INTEGER NOT NULL,
    "kind" "MessageKind" NOT NULL,
    "template" TEXT NOT NULL,
    "note" TEXT,
    "created_by_id" INTEGER,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "alert_messages_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sms_deliveries" (
    "id" SERIAL NOT NULL,
    "alert_id" INTEGER NOT NULL,
    "message_id" INTEGER NOT NULL,
    "alert_student_id" INTEGER,
    "guardian_id" INTEGER,
    "guardian_name" TEXT,
    "test_number_id" INTEGER,
    "phone_enc" TEXT NOT NULL,
    "body" TEXT NOT NULL,
    "parts" INTEGER NOT NULL,
    "encoding" TEXT NOT NULL,
    "simulated" BOOLEAN NOT NULL DEFAULT false,
    "priority" INTEGER NOT NULL DEFAULT 5,
    "status" "DeliveryStatus" NOT NULL DEFAULT 'QUEUED',
    "provider" TEXT,
    "provider_message_id" TEXT,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "next_attempt_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "last_error" TEXT,
    "sent_at" TIMESTAMPTZ(3),
    "delivered_at" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "sms_deliveries_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "delivery_events" (
    "id" SERIAL NOT NULL,
    "delivery_id" INTEGER NOT NULL,
    "at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "status" "DeliveryStatus" NOT NULL,
    "detail" TEXT,

    CONSTRAINT "delivery_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "call_attempts" (
    "id" SERIAL NOT NULL,
    "alert_id" INTEGER NOT NULL,
    "guardian_id" INTEGER,
    "alert_student_id" INTEGER,
    "user_id" INTEGER NOT NULL,
    "result" "CallResult" NOT NULL,
    "note" TEXT,
    "at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "call_attempts_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "alerts_idempotency_key_key" ON "alerts"("idempotency_key");

-- CreateIndex
CREATE INDEX "alerts_status_idx" ON "alerts"("status");

-- CreateIndex
CREATE UNIQUE INDEX "alert_classes_alert_id_class_name_key" ON "alert_classes"("alert_id", "class_name");

-- CreateIndex
CREATE INDEX "alert_students_alert_class_id_idx" ON "alert_students"("alert_class_id");

-- CreateIndex
CREATE UNIQUE INDEX "alert_students_alert_id_student_id_key" ON "alert_students"("alert_id", "student_id");

-- CreateIndex
CREATE INDEX "alert_messages_alert_id_idx" ON "alert_messages"("alert_id");

-- CreateIndex
CREATE INDEX "sms_deliveries_status_next_attempt_at_idx" ON "sms_deliveries"("status", "next_attempt_at");

-- CreateIndex
CREATE INDEX "sms_deliveries_alert_id_status_idx" ON "sms_deliveries"("alert_id", "status");

-- CreateIndex
CREATE INDEX "sms_deliveries_provider_provider_message_id_idx" ON "sms_deliveries"("provider", "provider_message_id");

-- CreateIndex
CREATE UNIQUE INDEX "sms_deliveries_message_id_alert_student_id_guardian_id_key" ON "sms_deliveries"("message_id", "alert_student_id", "guardian_id");

-- CreateIndex
CREATE INDEX "delivery_events_delivery_id_idx" ON "delivery_events"("delivery_id");

-- CreateIndex
CREATE INDEX "call_attempts_alert_id_idx" ON "call_attempts"("alert_id");

-- AddForeignKey
ALTER TABLE "alert_classes" ADD CONSTRAINT "alert_classes_alert_id_fkey" FOREIGN KEY ("alert_id") REFERENCES "alerts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "alert_students" ADD CONSTRAINT "alert_students_alert_id_fkey" FOREIGN KEY ("alert_id") REFERENCES "alerts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "alert_students" ADD CONSTRAINT "alert_students_alert_class_id_fkey" FOREIGN KEY ("alert_class_id") REFERENCES "alert_classes"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "alert_messages" ADD CONSTRAINT "alert_messages_alert_id_fkey" FOREIGN KEY ("alert_id") REFERENCES "alerts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sms_deliveries" ADD CONSTRAINT "sms_deliveries_alert_id_fkey" FOREIGN KEY ("alert_id") REFERENCES "alerts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sms_deliveries" ADD CONSTRAINT "sms_deliveries_message_id_fkey" FOREIGN KEY ("message_id") REFERENCES "alert_messages"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sms_deliveries" ADD CONSTRAINT "sms_deliveries_alert_student_id_fkey" FOREIGN KEY ("alert_student_id") REFERENCES "alert_students"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "delivery_events" ADD CONSTRAINT "delivery_events_delivery_id_fkey" FOREIGN KEY ("delivery_id") REFERENCES "sms_deliveries"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "call_attempts" ADD CONSTRAINT "call_attempts_alert_id_fkey" FOREIGN KEY ("alert_id") REFERENCES "alerts"("id") ON DELETE CASCADE ON UPDATE CASCADE;


-- Ręczne uzupełnienie: najwyżej jeden aktywny alert naraz (ochrona przed podwójnym startem z dwóch urządzeń).
CREATE UNIQUE INDEX "alerts_single_active" ON "alerts" ((true)) WHERE "status" = 'ACTIVE';

INSERT INTO "_prisma_migrations" ("id", "checksum", "finished_at", "migration_name", "started_at", "applied_steps_count") VALUES ('a4b84458-a551-9e97-eb78-7b3575dc43e0', '4e6cf762daa3806f2bdbf9ac8d22e727a29b2802ddc88961cc65f72c55e80a0c', now(), '20261019140000_alerts', now(), 1);

-- ===== Migracja 20261026120000_groups_notices =====
-- CreateEnum
CREATE TYPE "RecipientGroup" AS ENUM ('TEACHERS', 'STUDENTS', 'PARENTS');

-- AlterTable
ALTER TABLE "sms_deliveries" ADD COLUMN     "audience" "RecipientGroup",
ADD COLUMN     "bad_number" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN     "contact_key" TEXT,
ADD COLUMN     "notice_id" INTEGER,
ADD COLUMN     "sender" TEXT,
ALTER COLUMN "alert_id" DROP NOT NULL,
ALTER COLUMN "message_id" DROP NOT NULL;

-- AlterTable
ALTER TABLE "students" ADD COLUMN     "phone_enc" TEXT,
ADD COLUMN     "phone_hmac" TEXT;

-- CreateTable
CREATE TABLE "teachers" (
    "id" SERIAL NOT NULL,
    "first_name" TEXT NOT NULL,
    "last_name" TEXT NOT NULL,
    "position" TEXT,
    "phone_enc" TEXT NOT NULL,
    "phone_hmac" TEXT NOT NULL,
    "external_id" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "teachers_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notices" (
    "id" SERIAL NOT NULL,
    "body" TEXT NOT NULL,
    "sender" TEXT,
    "selection" JSONB NOT NULL,
    "summary" TEXT NOT NULL,
    "recipients" INTEGER NOT NULL,
    "parts" INTEGER NOT NULL,
    "encoding" TEXT NOT NULL,
    "emergency" BOOLEAN NOT NULL DEFAULT false,
    "idempotency_key" TEXT NOT NULL,
    "created_by_id" INTEGER NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "purged_at" TIMESTAMPTZ(3),

    CONSTRAINT "notices_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "teachers_phone_hmac_key" ON "teachers"("phone_hmac");

-- CreateIndex
CREATE UNIQUE INDEX "teachers_external_id_key" ON "teachers"("external_id");

-- CreateIndex
CREATE INDEX "teachers_last_name_first_name_idx" ON "teachers"("last_name", "first_name");

-- CreateIndex
CREATE UNIQUE INDEX "notices_idempotency_key_key" ON "notices"("idempotency_key");

-- CreateIndex
CREATE INDEX "notices_created_at_idx" ON "notices"("created_at");

-- CreateIndex
CREATE INDEX "sms_deliveries_notice_id_status_idx" ON "sms_deliveries"("notice_id", "status");

-- CreateIndex
CREATE INDEX "sms_deliveries_contact_key_idx" ON "sms_deliveries"("contact_key");

-- CreateIndex
CREATE INDEX "students_phone_hmac_idx" ON "students"("phone_hmac");

-- AddForeignKey
ALTER TABLE "sms_deliveries" ADD CONSTRAINT "sms_deliveries_notice_id_fkey" FOREIGN KEY ("notice_id") REFERENCES "notices"("id") ON DELETE CASCADE ON UPDATE CASCADE;


-- Każdy SMS należy albo do alertu (z falą komunikatów), albo do wiadomości do grup – nigdy do obu.
ALTER TABLE "sms_deliveries" ADD CONSTRAINT "sms_deliveries_owner_check" CHECK (
  ("alert_id" IS NOT NULL AND "message_id" IS NOT NULL AND "notice_id" IS NULL)
  OR ("alert_id" IS NULL AND "message_id" IS NULL AND "notice_id" IS NOT NULL)
);

INSERT INTO "_prisma_migrations" ("id", "checksum", "finished_at", "migration_name", "started_at", "applied_steps_count") VALUES ('93870e94-b0a5-c60a-c470-42a03f5accdc', '8222e3388c8f842d1c28eaacbc28bea32d497bf47487c32b753689cc8819d3c9', now(), '20261026120000_groups_notices', now(), 1);

COMMIT;
