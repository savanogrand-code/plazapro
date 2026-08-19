-- =======================================================
-- PLAZA CHAT VOICE NOTES & MEDIA STORAGE BUCKET MIGRATION
-- Run this in your Supabase SQL Editor:
-- =======================================================

-- 1. Create 'chat-media' public bucket
INSERT INTO storage.buckets (id, name, public) 
VALUES ('chat-media', 'chat-media', true)
ON CONFLICT (id) DO UPDATE SET public = true;

-- 2. Drop old policies if they exist to prevent duplicates
DROP POLICY IF EXISTS "Public chat media access" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users can upload chat media" ON storage.objects;

-- 3. Create RLS policies for chat media
CREATE POLICY "Public chat media access" ON storage.objects 
FOR SELECT USING ( bucket_id = 'chat-media' );

CREATE POLICY "Authenticated users can upload chat media" ON storage.objects 
FOR INSERT WITH CHECK ( bucket_id = 'chat-media' AND auth.role() = 'authenticated' );
