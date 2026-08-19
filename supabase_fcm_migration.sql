-- =======================================================
-- PLAZA PUSH NOTIFICATIONS (FCM) MIGRATION
-- Run this in your Supabase SQL Editor:
-- =======================================================

-- 1. Add fcm_token column to profiles table
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS fcm_token TEXT;

-- 2. Optional: Create index for quick lookup
CREATE INDEX IF NOT EXISTS idx_profiles_fcm_token ON profiles(fcm_token);
