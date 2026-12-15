-- HealthMate VKU Capstone — Initial PostgreSQL Schema & Row Level Security (RLS)
-- Apply via: supabase db push (or run in Supabase SQL Editor)

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Helper trigger to keep updated_at accurate on every update
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- ============================================================================
-- 1. user_profiles
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.user_profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  full_name TEXT NOT NULL DEFAULT 'HealthMate User',
  height_cm NUMERIC(5, 1) NOT NULL DEFAULT 170 CHECK (height_cm BETWEEN 80 AND 250),
  weight_kg NUMERIC(5, 1) NOT NULL DEFAULT 65 CHECK (weight_kg BETWEEN 20 AND 300),
  target_weight_kg NUMERIC(5, 1) NOT NULL DEFAULT 63 CHECK (target_weight_kg BETWEEN 20 AND 300),
  daily_water_goal_ml INTEGER NOT NULL DEFAULT 2200 CHECK (daily_water_goal_ml BETWEEN 500 AND 8000),
  daily_calorie_goal INTEGER NOT NULL DEFAULT 2000 CHECK (daily_calorie_goal BETWEEN 800 AND 6000),
  daily_sleep_goal_hours NUMERIC(3, 1) NOT NULL DEFAULT 7.5 CHECK (daily_sleep_goal_hours BETWEEN 3 AND 14),
  onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_user_profiles_updated_at
  BEFORE UPDATE ON public.user_profiles
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.user_profiles FROM anon;
GRANT SELECT, INSERT, UPDATE ON public.user_profiles TO authenticated;

CREATE POLICY user_profiles_select_own ON public.user_profiles
  FOR SELECT TO authenticated USING (auth.uid() = id);
CREATE POLICY user_profiles_insert_own ON public.user_profiles
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);
CREATE POLICY user_profiles_update_own ON public.user_profiles
  FOR UPDATE TO authenticated USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

-- ============================================================================
-- 2. water_logs
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.water_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  amount_ml INTEGER NOT NULL CHECK (amount_ml > 0 AND amount_ml <= 5000),
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_water_logs_user_date
  ON public.water_logs(user_id, logged_at DESC);

CREATE TRIGGER trg_water_logs_updated_at
  BEFORE UPDATE ON public.water_logs
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.water_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.water_logs FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.water_logs TO authenticated;

CREATE POLICY water_logs_own ON public.water_logs
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- ============================================================================
-- 3. sleep_logs
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.sleep_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  duration_hours NUMERIC(4, 2) NOT NULL CHECK (duration_hours > 0 AND duration_hours <= 24),
  quality INTEGER NOT NULL DEFAULT 4 CHECK (quality BETWEEN 1 AND 5),
  bedtime TIMESTAMPTZ NOT NULL,
  wake_time TIMESTAMPTZ NOT NULL,
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sleep_logs_user_date
  ON public.sleep_logs(user_id, logged_at DESC);

CREATE TRIGGER trg_sleep_logs_updated_at
  BEFORE UPDATE ON public.sleep_logs
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.sleep_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sleep_logs FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.sleep_logs TO authenticated;

CREATE POLICY sleep_logs_own ON public.sleep_logs
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- ============================================================================
-- 4. weight_logs
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.weight_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  weight_kg NUMERIC(5, 2) NOT NULL CHECK (weight_kg BETWEEN 20 AND 300),
  note TEXT,
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_weight_logs_user_date
  ON public.weight_logs(user_id, logged_at DESC);

CREATE TRIGGER trg_weight_logs_updated_at
  BEFORE UPDATE ON public.weight_logs
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.weight_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.weight_logs FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.weight_logs TO authenticated;

CREATE POLICY weight_logs_own ON public.weight_logs
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- ============================================================================
-- 5. workout_logs
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.workout_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  activity_type TEXT NOT NULL,
  duration_seconds INTEGER NOT NULL CHECK (duration_seconds > 0 AND duration_seconds <= 86400),
  calories_burned INTEGER NOT NULL CHECK (calories_burned >= 0 AND calories_burned <= 10000),
  note TEXT,
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_workout_logs_user_date
  ON public.workout_logs(user_id, logged_at DESC);

CREATE TRIGGER trg_workout_logs_updated_at
  BEFORE UPDATE ON public.workout_logs
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.workout_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.workout_logs FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.workout_logs TO authenticated;

CREATE POLICY workout_logs_own ON public.workout_logs
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- ============================================================================
-- 6. meal_logs
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.meal_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  meal_type TEXT NOT NULL CHECK (meal_type IN ('breakfast', 'lunch', 'dinner', 'snack')),
  calories INTEGER NOT NULL CHECK (calories >= 0 AND calories <= 10000),
  protein_g NUMERIC(6, 1) NOT NULL DEFAULT 0 CHECK (protein_g >= 0),
  carbs_g NUMERIC(6, 1) NOT NULL DEFAULT 0 CHECK (carbs_g >= 0),
  fat_g NUMERIC(6, 1) NOT NULL DEFAULT 0 CHECK (fat_g >= 0),
  source TEXT NOT NULL DEFAULT 'manual' CHECK (source IN ('manual', 'barcode', 'ocr', 'ai')),
  barcode TEXT,
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_meal_logs_user_date
  ON public.meal_logs(user_id, logged_at DESC);

CREATE TRIGGER trg_meal_logs_updated_at
  BEFORE UPDATE ON public.meal_logs
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.meal_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.meal_logs FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.meal_logs TO authenticated;

CREATE POLICY meal_logs_own ON public.meal_logs
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);
