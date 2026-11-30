REVOKE UPDATE ON public.profiles FROM authenticated, anon;
GRANT UPDATE (display_name, updated_at) ON public.profiles TO authenticated;
REVOKE INSERT ON public.profiles FROM authenticated, anon;
GRANT INSERT (id, display_name) ON public.profiles TO authenticated;

CREATE OR REPLACE FUNCTION public.award_lesson_xp()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  old_best integer := CASE WHEN TG_OP = 'UPDATE' THEN OLD.best_score ELSE 0 END;
  today date := (now() AT TIME ZONE 'utc')::date;
BEGIN
  NEW.best_score := GREATEST(0, LEAST(50, NEW.best_score));
  IF TG_OP = 'UPDATE' AND NEW.best_score < OLD.best_score THEN
    NEW.best_score := OLD.best_score;
  END IF;
  IF TG_OP = 'INSERT' OR NEW.best_score > old_best THEN
    UPDATE public.profiles p
       SET xp = p.xp + NEW.best_score * 5,
           streak = CASE
             WHEN p.last_lesson_date = today THEN p.streak
             WHEN p.last_lesson_date = today - 1 THEN p.streak + 1
             ELSE 1 END,
           last_lesson_date = today,
           updated_at = now()
     WHERE p.id = NEW.user_id;
  END IF;
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.award_lesson_xp() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS lesson_progress_award_xp ON public.lesson_progress;
CREATE TRIGGER lesson_progress_award_xp
BEFORE INSERT OR UPDATE OF best_score ON public.lesson_progress
FOR EACH ROW EXECUTE FUNCTION public.award_lesson_xp();