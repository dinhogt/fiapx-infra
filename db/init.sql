-- FIAP X — bootstrap do banco (B4, S-06, ADR-007, E-02).
-- Senhas via variáveis psql (nunca versionadas):
--   psql -v auth_password=... -v video_password=... -v notification_password=... -f init.sql
-- Idempotente: seguro reexecutar no Job db-init e no compose.

\set ON_ERROR_STOP on

CREATE EXTENSION IF NOT EXISTS citext;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS video;
CREATE SCHEMA IF NOT EXISTS notification;

REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON SCHEMA auth FROM PUBLIC;
REVOKE ALL ON SCHEMA video FROM PUBLIC;
REVOKE ALL ON SCHEMA notification FROM PUBLIC;

DO $do$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'auth_svc') THEN
    CREATE ROLE auth_svc LOGIN NOINHERIT;
  END IF;
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'video_svc') THEN
    CREATE ROLE video_svc LOGIN NOINHERIT;
  END IF;
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'notification_svc') THEN
    CREATE ROLE notification_svc LOGIN NOINHERIT;
  END IF;
END
$do$;

ALTER ROLE auth_svc WITH LOGIN PASSWORD :'auth_password';
ALTER ROLE video_svc WITH LOGIN PASSWORD :'video_password';
ALTER ROLE notification_svc WITH LOGIN PASSWORD :'notification_password';

ALTER ROLE auth_svc SET search_path TO auth;
ALTER ROLE video_svc SET search_path TO video;
ALTER ROLE notification_svc SET search_path TO notification;

GRANT CONNECT ON DATABASE :"dbname" TO auth_svc, video_svc, notification_svc;

-- citext fica em public; USAGE sem CREATE para tipar colunas nas migrações Prisma
GRANT USAGE ON SCHEMA public TO auth_svc, video_svc, notification_svc;

GRANT USAGE, CREATE ON SCHEMA auth TO auth_svc;
GRANT USAGE, CREATE ON SCHEMA video TO video_svc;
GRANT USAGE, CREATE ON SCHEMA notification TO notification_svc;

-- No RDS o master nao e superuser: precisa ser membro das roles para
-- ALTER DEFAULT PRIVILEGES FOR ROLE.
GRANT auth_svc, video_svc, notification_svc TO CURRENT_USER;

ALTER SCHEMA auth OWNER TO auth_svc;
ALTER SCHEMA video OWNER TO video_svc;
ALTER SCHEMA notification OWNER TO notification_svc;

ALTER DEFAULT PRIVILEGES FOR ROLE auth_svc IN SCHEMA auth
  GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON TABLES TO auth_svc;
ALTER DEFAULT PRIVILEGES FOR ROLE video_svc IN SCHEMA video
  GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON TABLES TO video_svc;
ALTER DEFAULT PRIVILEGES FOR ROLE notification_svc IN SCHEMA notification
  GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON TABLES TO notification_svc;
