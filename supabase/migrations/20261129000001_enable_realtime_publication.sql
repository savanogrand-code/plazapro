-- ==============================================================================
-- PLAZA SUPER-APP — ENABLE SUPABASE REALTIME PUBLICATION
-- Migration: 20261129000001_enable_realtime_publication.sql
-- Ensures all tables streamed by the Flutter client are published to supabase_realtime.
-- ==============================================================================

DO $$
DECLARE
  t TEXT;
  tables TEXT[] := ARRAY[
    'notifications',
    'messages',
    'conversations',
    'offers',
    'campus_announcements'
  ];
BEGIN
  FOREACH t IN ARRAY tables LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = t
    ) THEN
      EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', t);
    END IF;
  END LOOP;
END $$;
