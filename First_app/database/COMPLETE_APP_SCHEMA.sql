-- ============================================================================
-- COMPLETE SMART HOME DATABASE SCHEMA
-- Combines your friend's working ESP32 pattern with your app's features
-- ============================================================================
-- 
-- KEY FEATURES:
-- ✅ TEXT ids for boards/switches (ESP32 compatible)
-- ✅ UUID ids for homes/rooms/timers (auto-generated)
-- ✅ RLS policies allow anon access (no 401 errors!)
-- ✅ Complete feature set: homes, rooms, sharing, timers, logs
-- ✅ Test data included for BOARD_001
-- 
-- APPLY THIS IN: Supabase Dashboard → SQL Editor → Paste All → RUN
-- ============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- DROP EXISTING TABLES (Clean slate)
-- ============================================================================

DROP TABLE IF EXISTS device_logs CASCADE;
DROP TABLE IF EXISTS timers CASCADE;
DROP TABLE IF EXISTS switches CASCADE;
DROP TABLE IF EXISTS boards CASCADE;
DROP TABLE IF EXISTS home_shares CASCADE;
DROP TABLE IF EXISTS home_members CASCADE;
DROP TABLE IF EXISTS rooms CASCADE;
DROP TABLE IF EXISTS homes CASCADE;
DROP TABLE IF EXISTS user_profiles CASCADE;

-- ============================================================================
-- USER PROFILES TABLE
-- ============================================================================

CREATE TABLE public.user_profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username TEXT UNIQUE NOT NULL,
  email TEXT UNIQUE NOT NULL,
  display_name TEXT,
  full_name TEXT,
  location TEXT DEFAULT '',
  role TEXT DEFAULT 'user' CHECK (role IN ('admin', 'user', 'guest')),
  is_active BOOLEAN DEFAULT true,
  timezone TEXT DEFAULT 'UTC',
  preferences JSONB DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- HOMES TABLE (UUID - auto-generated)
-- ============================================================================

CREATE TABLE public.homes (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  wallpaper_path TEXT,
  address TEXT,
  city TEXT,
  country TEXT,
  location TEXT,
  timezone TEXT DEFAULT 'UTC',
  is_primary BOOLEAN DEFAULT false,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- ROOMS TABLE (UUID - auto-generated)
-- ============================================================================

CREATE TABLE public.rooms (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  home_id UUID NOT NULL REFERENCES public.homes(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  icon TEXT DEFAULT 'meeting_room',
  display_order INTEGER DEFAULT 0,
  metadata JSONB DEFAULT '{}',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- BOARDS TABLE (TEXT id - ESP32 compatible!)
-- ============================================================================

CREATE TABLE public.boards (
  id TEXT PRIMARY KEY,  -- "BOARD_001", "BOARD_002", etc.
  home_id UUID REFERENCES public.homes(id) ON DELETE SET NULL,
  room_id UUID REFERENCES public.rooms(id) ON DELETE SET NULL,
  owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  location TEXT,
  mac_address TEXT,  -- Optional: actual MAC address for reference
  status TEXT DEFAULT 'offline' CHECK (status IN ('online', 'offline', 'maintenance')),
  firmware_version TEXT,
  last_online TIMESTAMP WITH TIME ZONE,
  connection_info JSONB DEFAULT '{}',
  metadata JSONB DEFAULT '{}',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- SWITCHES TABLE (TEXT id - ESP32 compatible!)
-- ============================================================================

CREATE TABLE public.switches (
  id TEXT PRIMARY KEY,  -- "BOARD_001_switch_1", etc.
  board_id TEXT NOT NULL REFERENCES public.boards(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  type TEXT DEFAULT 'light' CHECK (type IN ('light', 'fan', 'ac', 'heater', 'plug', 'other')),
  icon TEXT,
  position INTEGER NOT NULL,  -- 0, 1, 2, 3 for 4-switch boards
  state BOOLEAN DEFAULT false,
  is_enabled BOOLEAN DEFAULT true,
  last_state_change TIMESTAMP WITH TIME ZONE,
  power_rating DECIMAL(10,2),
  location TEXT DEFAULT '',
  alexa_enabled BOOLEAN DEFAULT true,
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(board_id, position)
);

-- ============================================================================
-- HOME MEMBERS TABLE (for multi-user access)
-- ============================================================================

CREATE TABLE public.home_members (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  home_id UUID NOT NULL REFERENCES public.homes(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role TEXT DEFAULT 'member' CHECK (role IN ('owner', 'admin', 'member')),
  permissions JSONB DEFAULT '{"can_control": true, "can_add_devices": false, "can_delete_devices": false}',
  invited_by UUID REFERENCES auth.users(id),
  joined_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(home_id, user_id)
);

-- ============================================================================
-- HOME SHARES TABLE (for sharing between users)
-- ============================================================================

CREATE TABLE public.home_shares (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  home_id UUID NOT NULL REFERENCES public.homes(id) ON DELETE CASCADE,
  owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  shared_with_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  can_control BOOLEAN DEFAULT true,
  shared_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  expires_at TIMESTAMP WITH TIME ZONE,
  metadata JSONB DEFAULT '{}',
  UNIQUE(home_id, shared_with_id)
);

-- ============================================================================
-- TIMERS TABLE (UUID - auto-generated)
-- ============================================================================

CREATE TABLE public.timers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  switch_id TEXT NOT NULL REFERENCES public.switches(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT,
  type TEXT DEFAULT 'scheduled' CHECK (type IN ('scheduled', 'prescheduled', 'countdown')),
  time TEXT NOT NULL,  -- HH:MM format
  trigger_time TIME,
  days TEXT[] DEFAULT '{}',
  days_of_week INTEGER[] DEFAULT '{}',
  action BOOLEAN NOT NULL DEFAULT true,  -- true = turn ON, false = turn OFF
  state BOOLEAN DEFAULT true,
  is_enabled BOOLEAN DEFAULT true,
  is_active BOOLEAN DEFAULT true,
  scheduled_date TIMESTAMP WITH TIME ZONE,
  last_run TIMESTAMP WITH TIME ZONE,
  next_run TIMESTAMP WITH TIME ZONE,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- DEVICE LOGS TABLE (for activity tracking)
-- ============================================================================

CREATE TABLE public.device_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  switch_id TEXT NOT NULL REFERENCES public.switches(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id),
  action TEXT NOT NULL,  -- 'turned_on', 'turned_off', 'timer_on', 'timer_off'
  previous_state JSONB,
  new_state JSONB,
  triggered_by TEXT DEFAULT 'manual',  -- 'manual', 'timer', 'physical', 'app'
  user_name TEXT,
  ip_address INET,
  user_agent TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================================

-- User profiles
CREATE INDEX idx_user_profiles_username ON public.user_profiles(username);
CREATE INDEX idx_user_profiles_email ON public.user_profiles(email);

-- Homes
CREATE INDEX idx_homes_user_id ON public.homes(user_id);
CREATE INDEX idx_homes_is_active ON public.homes(is_active);

-- Rooms
CREATE INDEX idx_rooms_home_id ON public.rooms(home_id);
CREATE INDEX idx_rooms_display_order ON public.rooms(display_order);

-- Boards (CRITICAL for ESP32)
CREATE INDEX idx_boards_home_id ON public.boards(home_id);
CREATE INDEX idx_boards_room_id ON public.boards(room_id);
CREATE INDEX idx_boards_owner_id ON public.boards(owner_id);
CREATE INDEX idx_boards_status ON public.boards(status);
CREATE INDEX idx_boards_mac_address ON public.boards(mac_address);

-- Switches (MOST CRITICAL for ESP32)
CREATE INDEX idx_switches_board_id ON public.switches(board_id);
CREATE INDEX idx_switches_position ON public.switches(board_id, position);
CREATE INDEX idx_switches_state ON public.switches(state);

-- Home members
CREATE INDEX idx_home_members_home_id ON public.home_members(home_id);
CREATE INDEX idx_home_members_user_id ON public.home_members(user_id);

-- Home shares
CREATE INDEX idx_home_shares_home_id ON public.home_shares(home_id);
CREATE INDEX idx_home_shares_shared_with ON public.home_shares(shared_with_id);

-- Timers
CREATE INDEX idx_timers_switch_id ON public.timers(switch_id);
CREATE INDEX idx_timers_user_id ON public.timers(user_id);
CREATE INDEX idx_timers_is_enabled ON public.timers(is_enabled);

-- Device logs
CREATE INDEX idx_device_logs_switch_id ON public.device_logs(switch_id);
CREATE INDEX idx_device_logs_user_id ON public.device_logs(user_id);
CREATE INDEX idx_device_logs_created_at ON public.device_logs(created_at);

-- ============================================================================
-- ENABLE ROW LEVEL SECURITY - WITH DEVELOPMENT OPTIONS
-- ============================================================================

-- OPTION 1: Enable RLS (recommended for production)
ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.homes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.boards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.switches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.home_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.home_shares ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.timers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.device_logs ENABLE ROW LEVEL SECURITY;

-- OPTION 2: DISABLE RLS FOR DEVELOPMENT/DEBUGGING (Uncomment if needed)
-- WARNING: This disables security - only use for local development!
-- 
-- ALTER TABLE public.user_profiles DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.homes DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.rooms DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.boards DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.switches DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.home_members DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.home_shares DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.timers DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.device_logs DISABLE ROW LEVEL SECURITY;

-- ============================================================================
-- RLS POLICIES - ALLOW ESP32 (anon) ACCESS
-- ============================================================================

-- ============================================================================
-- USER PROFILES POLICIES - RELAXED FOR SELF-HOSTED
-- ============================================================================

-- Allow authenticated users to manage their own profiles
CREATE POLICY "Users can manage their own profile"
ON public.user_profiles FOR ALL
TO authenticated
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);

-- Allow anon to read profiles (for sharing features)
CREATE POLICY "Allow anon to read profiles"
ON public.user_profiles FOR SELECT
TO anon
USING (true);

-- CRITICAL: Allow system/triggers to insert profiles during registration
CREATE POLICY "Allow system to insert profiles"
ON public.user_profiles FOR INSERT
TO anon, authenticated
WITH CHECK (true);

-- Allow anon to update profiles (for self-hosted flexibility)
CREATE POLICY "Allow anon to update profiles"
ON public.user_profiles FOR UPDATE
TO anon
USING (true)
WITH CHECK (true);

-- ============================================================================
-- HOMES POLICIES
-- ============================================================================

CREATE POLICY "Users can view their own homes"
ON public.homes FOR SELECT
TO authenticated
USING (
  user_id = auth.uid() OR
  id IN (SELECT home_id FROM public.home_shares WHERE shared_with_id = auth.uid())
);

CREATE POLICY "Users can insert their own homes"
ON public.homes FOR INSERT
TO authenticated
WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update their own homes"
ON public.homes FOR UPDATE
TO authenticated
USING (user_id = auth.uid());

CREATE POLICY "Users can delete their own homes"
ON public.homes FOR DELETE
TO authenticated
USING (user_id = auth.uid());

-- ============================================================================
-- ROOMS POLICIES
-- ============================================================================

CREATE POLICY "Users can view rooms in their homes"
ON public.rooms FOR SELECT
TO authenticated
USING (
  home_id IN (
    SELECT id FROM public.homes WHERE user_id = auth.uid()
  ) OR
  home_id IN (
    SELECT home_id FROM public.home_shares WHERE shared_with_id = auth.uid()
  )
);

CREATE POLICY "Users can insert rooms in their homes"
ON public.rooms FOR INSERT
TO authenticated
WITH CHECK (
  home_id IN (SELECT id FROM public.homes WHERE user_id = auth.uid())
);

CREATE POLICY "Users can update rooms in their homes"
ON public.rooms FOR UPDATE
TO authenticated
USING (
  home_id IN (SELECT id FROM public.homes WHERE user_id = auth.uid())
);

CREATE POLICY "Users can delete rooms in their homes"
ON public.rooms FOR DELETE
TO authenticated
USING (
  home_id IN (SELECT id FROM public.homes WHERE user_id = auth.uid())
);

-- ============================================================================
-- BOARDS POLICIES - ALLOW ESP32 (anon) ACCESS
-- ============================================================================

-- Allow ESP32 (anon) to read ALL boards (needs to check if claimed)
CREATE POLICY "Allow anon to read boards"
ON public.boards FOR SELECT
TO anon, authenticated
USING (true);

-- Allow ESP32 (anon) to update boards (for heartbeat)
CREATE POLICY "Allow anon to update boards"
ON public.boards FOR UPDATE
TO anon, authenticated
USING (true)
WITH CHECK (true);

-- Allow ESP32 (anon) to insert boards
CREATE POLICY "Allow anon to insert boards"
ON public.boards FOR INSERT
TO anon, authenticated
WITH CHECK (true);

-- Only authenticated users can delete boards
CREATE POLICY "Users can delete their own boards"
ON public.boards FOR DELETE
TO authenticated
USING (owner_id = auth.uid());

-- ============================================================================
-- SWITCHES POLICIES - ALLOW ESP32 (anon) ACCESS
-- ============================================================================

-- Allow ESP32 (anon) to read ALL switches (needs current states)
CREATE POLICY "Allow anon to read switches"
ON public.switches FOR SELECT
TO anon, authenticated
USING (true);

-- Allow ESP32 (anon) to update switches (for control)
CREATE POLICY "Allow anon to update switches"
ON public.switches FOR UPDATE
TO anon, authenticated
USING (true)
WITH CHECK (true);

-- Allow ESP32 (anon) to insert switches
CREATE POLICY "Allow anon to insert switches"
ON public.switches FOR INSERT
TO anon, authenticated
WITH CHECK (true);

-- Only authenticated users can delete switches
CREATE POLICY "Users can delete switches on their boards"
ON public.switches FOR DELETE
TO authenticated
USING (
  board_id IN (SELECT id FROM public.boards WHERE owner_id = auth.uid())
);

-- ============================================================================
-- HOME MEMBERS POLICIES
-- ============================================================================

CREATE POLICY "Users can view members of their homes"
ON public.home_members FOR SELECT
TO authenticated
USING (
  home_id IN (SELECT id FROM public.homes WHERE user_id = auth.uid()) OR
  user_id = auth.uid()
);

CREATE POLICY "Home owners can manage members"
ON public.home_members FOR ALL
TO authenticated
USING (
  home_id IN (SELECT id FROM public.homes WHERE user_id = auth.uid())
);

-- ============================================================================
-- HOME SHARES POLICIES
-- ============================================================================

CREATE POLICY "Users can view shares for their homes"
ON public.home_shares FOR SELECT
TO authenticated
USING (
  owner_id = auth.uid() OR shared_with_id = auth.uid()
);

CREATE POLICY "Home owners can create shares"
ON public.home_shares FOR INSERT
TO authenticated
WITH CHECK (
  home_id IN (SELECT id FROM public.homes WHERE user_id = auth.uid())
);

CREATE POLICY "Home owners can update shares"
ON public.home_shares FOR UPDATE
TO authenticated
USING (owner_id = auth.uid());

CREATE POLICY "Home owners can delete shares"
ON public.home_shares FOR DELETE
TO authenticated
USING (owner_id = auth.uid());

-- ============================================================================
-- TIMERS POLICIES
-- ============================================================================

CREATE POLICY "Users can view timers for their switches"
ON public.timers FOR SELECT
TO authenticated
USING (
  switch_id IN (
    SELECT s.id FROM public.switches s
    JOIN public.boards b ON s.board_id = b.id
    WHERE b.owner_id = auth.uid()
  )
);

CREATE POLICY "Users can manage timers for their switches"
ON public.timers FOR ALL
TO authenticated
USING (
  switch_id IN (
    SELECT s.id FROM public.switches s
    JOIN public.boards b ON s.board_id = b.id
    WHERE b.owner_id = auth.uid()
  )
);

-- ============================================================================
-- DEVICE LOGS POLICIES
-- ============================================================================

-- Allow ESP32 (anon) to INSERT logs
CREATE POLICY "Allow anon to insert logs"
ON public.device_logs FOR INSERT
TO anon, authenticated
WITH CHECK (true);

-- Allow anon to read logs (for debugging)
CREATE POLICY "Allow anon to read logs"
ON public.device_logs FOR SELECT
TO anon, authenticated
USING (true);

-- Users can view logs for their switches
CREATE POLICY "Users can view logs for their switches"
ON public.device_logs FOR SELECT
TO authenticated
USING (
  switch_id IN (
    SELECT s.id FROM public.switches s
    JOIN public.boards b ON s.board_id = b.id
    WHERE b.owner_id = auth.uid()
  )
);

-- ============================================================================
-- FUNCTIONS
-- ============================================================================

-- Update timestamp function
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- MANUAL PROFILE CREATION FUNCTION - For self-hosted debugging
CREATE OR REPLACE FUNCTION public.create_user_profile_manual(
  user_id UUID,
  user_email TEXT DEFAULT NULL
)
RETURNS BOOLEAN AS $$
DECLARE
  user_record RECORD;
  profile_created BOOLEAN := FALSE;
BEGIN
  -- Get user details from auth.users
  SELECT * INTO user_record FROM auth.users WHERE id = user_id;
  
  IF user_record.id IS NULL THEN
    RAISE NOTICE 'User with ID % not found in auth.users', user_id;
    RETURN FALSE;
  END IF;
  
  -- Create or update profile
  INSERT INTO public.user_profiles (
    id,
    username,
    email,
    display_name,
    full_name,
    location,
    role,
    is_active,
    timezone,
    preferences
  )
  VALUES (
    user_record.id,
    COALESCE(user_record.raw_user_meta_data->>'username', split_part(COALESCE(user_record.email, user_email, 'user'), '@', 1)),
    COALESCE(user_record.email, user_email, 'unknown@example.com'),
    COALESCE(user_record.raw_user_meta_data->>'display_name', split_part(COALESCE(user_record.email, user_email, 'user'), '@', 1)),
    COALESCE(user_record.raw_user_meta_data->>'full_name', COALESCE(user_record.email, user_email, 'Unknown User')),
    COALESCE(user_record.raw_user_meta_data->>'location', ''),
    'user',
    true,
    'UTC',
    '{}'
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    updated_at = NOW();
  
  profile_created := TRUE;
  RAISE NOTICE 'Profile created/updated for user: % (email: %)', user_record.id, COALESCE(user_record.email, user_email);
  
  RETURN profile_created;
EXCEPTION
  WHEN OTHERS THEN
    RAISE NOTICE 'Error creating profile for user %: %', user_id, SQLERRM;
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- FUNCTION TO CHECK AND CREATE MISSING PROFILES
CREATE OR REPLACE FUNCTION public.sync_missing_user_profiles()
RETURNS TABLE(user_id UUID, email TEXT, profile_created BOOLEAN) AS $$
DECLARE
  user_record RECORD;
  created BOOLEAN;
BEGIN
  -- Find users in auth.users who don't have profiles
  FOR user_record IN 
    SELECT au.id, au.email, au.raw_user_meta_data, au.created_at
    FROM auth.users au
    LEFT JOIN public.user_profiles up ON au.id = up.id
    WHERE up.id IS NULL
  LOOP
    -- Create profile for each missing user
    SELECT public.create_user_profile_manual(user_record.id, user_record.email) INTO created;
    
    -- Return the result
    user_id := user_record.id;
    email := user_record.email;
    profile_created := created;
    RETURN NEXT;
  END LOOP;
  
  RETURN;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Auto-create user profile on signup - ENHANCED FOR SELF-HOSTED
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  -- Log the trigger execution for debugging
  RAISE NOTICE 'Creating user profile for: % (ID: %)', NEW.email, NEW.id;
  
  INSERT INTO public.user_profiles (
    id,
    username,
    email,
    display_name,
    full_name,
    location,
    role,
    is_active,
    timezone,
    preferences
  )
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'username', split_part(NEW.email, '@', 1)),
    COALESCE(NEW.email, 'unknown@example.com'),
    COALESCE(NEW.raw_user_meta_data->>'display_name', split_part(COALESCE(NEW.email, 'user'), '@', 1)),
    COALESCE(NEW.raw_user_meta_data->>'full_name', COALESCE(NEW.email, 'Unknown User')),
    COALESCE(NEW.raw_user_meta_data->>'location', ''),
    'user',
    true,
    'UTC',
    '{}'
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    updated_at = NOW();
  
  -- Log successful creation
  RAISE NOTICE 'User profile created successfully for: %', NEW.email;
  
  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    -- Log any errors but don't fail the user creation
    RAISE NOTICE 'Error creating user profile for %: %', NEW.email, SQLERRM;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- TRIGGERS
-- ============================================================================

-- Auto-create user profile on signup
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Update timestamp triggers
DROP TRIGGER IF EXISTS update_homes_updated_at ON public.homes;
CREATE TRIGGER update_homes_updated_at
  BEFORE UPDATE ON public.homes
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_rooms_updated_at ON public.rooms;
CREATE TRIGGER update_rooms_updated_at
  BEFORE UPDATE ON public.rooms
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_boards_updated_at ON public.boards;
CREATE TRIGGER update_boards_updated_at
  BEFORE UPDATE ON public.boards
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_switches_updated_at ON public.switches;
CREATE TRIGGER update_switches_updated_at
  BEFORE UPDATE ON public.switches
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_timers_updated_at ON public.timers;
CREATE TRIGGER update_timers_updated_at
  BEFORE UPDATE ON public.timers
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- ENABLE REALTIME (Optional)
-- ============================================================================

-- Uncomment if you want real-time updates
-- ALTER PUBLICATION supabase_realtime ADD TABLE public.switches;
-- ALTER PUBLICATION supabase_realtime ADD TABLE public.boards;
-- ALTER PUBLICATION supabase_realtime ADD TABLE public.timers;

-- ============================================================================
-- INSERT TEST DATA FOR BOARD_001
-- ============================================================================

-- Insert test board
INSERT INTO public.boards (id, name, status, is_active)
VALUES ('BOARD_001', 'ESP32 Test Board', 'offline', true)
ON CONFLICT (id) DO NOTHING;

-- Insert 4 test switches
INSERT INTO public.switches (id, board_id, name, position, state, is_enabled)
VALUES 
  ('BOARD_001_switch_1', 'BOARD_001', 'Light 1', 0, false, true),
  ('BOARD_001_switch_2', 'BOARD_001', 'Light 2', 1, false, true),
  ('BOARD_001_switch_3', 'BOARD_001', 'Light 3', 2, false, true),
  ('BOARD_001_switch_4', 'BOARD_001', 'Light 4', 3, false, true)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- VERIFICATION AND DEBUG QUERIES
-- ============================================================================

-- 1. Check board exists
SELECT * FROM public.boards WHERE id = 'BOARD_001';

-- 2. Check switches exist
SELECT * FROM public.switches WHERE board_id = 'BOARD_001' ORDER BY position;

-- 3. Verify RLS policies for user_profiles
SELECT schemaname, tablename, policyname, roles, cmd
FROM pg_policies
WHERE tablename = 'user_profiles'
ORDER BY policyname;

-- 4. Check if trigger exists
SELECT tgname, tgrelid::regclass, tgfoid::regproc
FROM pg_trigger
WHERE tgname = 'on_auth_user_created';

-- 5. Test anon access (simulate ESP32)
SET ROLE anon;
SELECT * FROM public.boards WHERE id = 'BOARD_001';
SELECT * FROM public.switches WHERE board_id = 'BOARD_001';
RESET ROLE;

-- ============================================================================
-- DEBUG QUERIES FOR USER REGISTRATION ISSUES
-- ============================================================================

-- 6. Check existing users and profiles
SELECT 
  au.id,
  au.email,
  au.email_confirmed_at,
  au.created_at as auth_created,
  up.id as profile_id,
  up.username,
  up.created_at as profile_created
FROM auth.users au
LEFT JOIN public.user_profiles up ON au.id = up.id
ORDER BY au.created_at DESC
LIMIT 10;

-- 7. Find users without profiles
SELECT 
  au.id,
  au.email,
  au.created_at,
  'MISSING PROFILE' as status
FROM auth.users au
LEFT JOIN public.user_profiles up ON au.id = up.id
WHERE up.id IS NULL;

-- 8. Manual profile creation for missing users (run if needed)
-- SELECT * FROM public.sync_missing_user_profiles();

-- 9. Test profile creation permissions
-- INSERT INTO public.user_profiles (id, username, email) 
-- VALUES ('00000000-0000-0000-0000-000000000000', 'test_user', 'test@example.com');
-- DELETE FROM public.user_profiles WHERE id = '00000000-0000-0000-0000-000000000000';

-- ============================================================================
-- SUCCESS MESSAGE
-- ============================================================================

SELECT 
  'DATABASE SCHEMA APPLIED SUCCESSFULLY!' as status,
  'TEXT ids for ESP32 compatibility' as boards_switches,
  'UUID ids for app features' as homes_rooms,
  'RLS allows anon access (no 401!)' as esp32_ready,
  'Test data created for BOARD_001' as test_data,
  'All features ready: homes, rooms, sharing, timers' as features;

-- ============================================================================
-- DONE! 🎉
-- ============================================================================
