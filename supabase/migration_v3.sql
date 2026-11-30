-- =============================================================================
-- MIGRATION V3 :
-- 1. Comptes étudiants/enseignants désactivés par défaut jusqu'à activation par le directeur
-- 2. Autorisation de suppression des séances par l'enseignant (et le directeur)
-- 3. Absences des enseignants avec délai de justification de 24h et sanction financière sur salaire
-- Idempotent : Peut être exécuté plusieurs fois sans erreur dans le SQL Editor Supabase.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. ACTIVATION OBLIGATOIRE PAR LE DIRECTEUR POUR TOUT NOUVEAU COMPTE
-- -----------------------------------------------------------------------------
ALTER TABLE public.profiles
    ALTER COLUMN is_active SET DEFAULT false;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    requested_role TEXT;
    safe_role TEXT;
    user_full_name TEXT;
BEGIN
    requested_role := NEW.raw_user_meta_data->>'role';
    IF requested_role IN ('student', 'teacher') THEN
        safe_role := requested_role;
    ELSE
        safe_role := 'student';
    END IF;

    user_full_name := COALESCE(
        NULLIF(TRIM(NEW.raw_user_meta_data->>'full_name'), ''),
        split_part(NEW.email, '@', 1)
    );

    -- Tout nouveau compte étudiant ou enseignant démarre désactivé (is_active = false)
    -- jusqu'à activation explicite par le directeur.
    INSERT INTO public.profiles (id, email, full_name, role, is_active)
    VALUES (NEW.id, NEW.email, user_full_name, safe_role, false);

    RETURN NEW;
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. SUPPRESSION D'UNE SÉANCE PAR L'ENSEIGNANT OU LE DIRECTEUR
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "sessions_delete_teacher_or_director" ON public.sessions;
CREATE POLICY "sessions_delete_teacher_or_director"
    ON public.sessions FOR DELETE
    USING (
        public.get_my_role() = 'director'
        OR (public.get_my_role() = 'teacher' AND teacher_id = auth.uid())
    );

-- -----------------------------------------------------------------------------
-- 3. ABSENCES DES ENSEIGNANTS (JUSTIFICATION SOUS 24H / SANCTION FINANCIÈRE)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.teacher_absences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    teacher_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    session_id UUID REFERENCES public.sessions(id) ON DELETE SET NULL,
    absence_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    deadline_at TIMESTAMPTZ NOT NULL DEFAULT (now() + INTERVAL '24 hours'),
    status TEXT NOT NULL DEFAULT 'unjustified'
        CHECK (status IN ('unjustified', 'pending', 'accepted', 'rejected', 'penalized')),
    justification_reason TEXT,
    justification_file_path TEXT,
    justified_at TIMESTAMPTZ,
    director_comment TEXT,
    penalty_amount NUMERIC(10, 2) NOT NULL DEFAULT 50.00 CHECK (penalty_amount >= 0),
    penalty_applied BOOLEAN NOT NULL DEFAULT false,
    recorded_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_teacher_absences_teacher_date
    ON public.teacher_absences(teacher_id, absence_date DESC);

ALTER TABLE public.teacher_absences ENABLE ROW LEVEL SECURITY;

-- Lecture : le directeur voit tout, l'enseignant voit uniquement ses propres absences
DROP POLICY IF EXISTS "teacher_absences_select" ON public.teacher_absences;
CREATE POLICY "teacher_absences_select"
    ON public.teacher_absences FOR SELECT
    USING (
        public.get_my_role() = 'director'
        OR (public.get_my_role() = 'teacher' AND teacher_id = auth.uid())
    );

-- Gestion complète par le directeur
DROP POLICY IF EXISTS "teacher_absences_manage_director" ON public.teacher_absences;
CREATE POLICY "teacher_absences_manage_director"
    ON public.teacher_absences FOR ALL
    USING (public.get_my_role() = 'director')
    WITH CHECK (public.get_my_role() = 'director');

-- Soumission de justificatif par l'enseignant uniquement dans les 24h
DROP POLICY IF EXISTS "teacher_absences_submit_teacher" ON public.teacher_absences;
CREATE POLICY "teacher_absences_submit_teacher"
    ON public.teacher_absences FOR UPDATE
    USING (
        public.get_my_role() = 'teacher'
        AND teacher_id = auth.uid()
        AND status = 'unjustified'
        AND now() <= deadline_at
    )
    WITH CHECK (
        public.get_my_role() = 'teacher'
        AND teacher_id = auth.uid()
        AND status = 'pending'
    );

-- Autoriser les enseignants à déposer une pièce justificative dans leur dossier du bucket 'justifications'
DROP POLICY IF EXISTS "justifications_storage_insert_teacher" ON storage.objects;
CREATE POLICY "justifications_storage_insert_teacher"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'justifications'
        AND public.get_my_role() = 'teacher'
        AND (storage.foldername(name))[1] = auth.uid()::TEXT
    );

-- Fonction RPC pour appliquer automatiquement la sanction financière après expiration des 24h
CREATE OR REPLACE FUNCTION public.apply_expired_teacher_absence_penalties()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_row RECORD;
    v_count INT := 0;
BEGIN
    FOR v_row IN
        SELECT id, teacher_id, penalty_amount
        FROM public.teacher_absences
        WHERE status = 'unjustified'
          AND now() > deadline_at
    LOOP
        UPDATE public.teacher_absences
        SET status = 'penalized',
            penalty_applied = true,
            director_comment = COALESCE(
                NULLIF(TRIM(director_comment), ''),
                'Délai de justification de 24h dépassé : retenue financière appliquée sur salaire.'
            )
        WHERE id = v_row.id;

        INSERT INTO public.notifications (user_id, title, body, is_read)
        VALUES (
            v_row.teacher_id,
            'Sanction financière appliquée (24h dépassées)',
            'Le délai de 24h pour justifier votre absence est expiré. Une retenue sur salaire de ' ||
            COALESCE(v_row.penalty_amount, 0)::TEXT || ' DT a été appliquée.',
            false
        );

        v_count := v_count + 1;
    END LOOP;

    RETURN v_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.apply_expired_teacher_absence_penalties() TO authenticated;

-- Mettre à jour le trigger d'audit pour tracer aussi teacher_absences
CREATE OR REPLACE FUNCTION public.process_audit_trail()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_actor_id UUID;
    v_actor_name TEXT := 'Système';
    v_actor_role TEXT := 'system';
    v_record_id UUID;
    v_desc TEXT;
BEGIN
    v_actor_id := auth.uid();

    IF v_actor_id IS NOT NULL THEN
        SELECT full_name, role INTO v_actor_name, v_actor_role
        FROM public.profiles
        WHERE id = v_actor_id;
    END IF;

    IF TG_OP = 'DELETE' THEN
        v_record_id := OLD.id;
        v_desc := 'Suppression dans ' || TG_TABLE_NAME;
    ELSE
        v_record_id := NEW.id;
        IF TG_OP = 'INSERT' THEN
            v_desc := 'Création dans ' || TG_TABLE_NAME;
        ELSE
            v_desc := 'Modification dans ' || TG_TABLE_NAME;
        END IF;
    END IF;

    IF TG_TABLE_NAME = 'attendances' THEN
        IF TG_OP = 'INSERT' THEN
            v_desc := 'Enregistrement présence (' || COALESCE(NEW.status, '') || ')';
        ELSIF TG_OP = 'UPDATE' THEN
            v_desc := 'Changement présence : ' || COALESCE(OLD.status, '') || ' -> ' || COALESCE(NEW.status, '') ||
                      ' [' || COALESCE(NEW.validation_status, 'validated') || ']';
        END IF;
    ELSIF TG_TABLE_NAME = 'justifications' THEN
        IF TG_OP = 'INSERT' THEN
            v_desc := 'Dépôt justificatif absence';
        ELSIF TG_OP = 'UPDATE' THEN
            v_desc := 'Statut justificatif : ' || COALESCE(OLD.status, '') || ' -> ' || COALESCE(NEW.status, '');
        END IF;
    ELSIF TG_TABLE_NAME = 'teacher_absences' THEN
        IF TG_OP = 'INSERT' THEN
            v_desc := 'Absence enseignant signalée (délai 24h, retenue ' || COALESCE(NEW.penalty_amount, 0)::TEXT || ' DT)';
        ELSIF TG_OP = 'UPDATE' THEN
            v_desc := 'Absence enseignant : ' || COALESCE(OLD.status, '') || ' -> ' || COALESCE(NEW.status, '');
        END IF;
    END IF;

    INSERT INTO public.audit_logs (
        actor_id,
        actor_name,
        actor_role,
        action,
        table_name,
        record_id,
        old_data,
        new_data,
        description,
        created_at
    ) VALUES (
        v_actor_id,
        COALESCE(v_actor_name, 'Inconnu'),
        COALESCE(v_actor_role, 'unknown'),
        TG_OP,
        TG_TABLE_NAME,
        v_record_id,
        CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) ELSE NULL END,
        CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) ELSE NULL END,
        v_desc,
        now()
    );

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_teacher_absences ON public.teacher_absences;
CREATE TRIGGER trg_audit_teacher_absences
    AFTER INSERT OR UPDATE OR DELETE ON public.teacher_absences
    FOR EACH ROW
    EXECUTE FUNCTION public.process_audit_trail();

-- -----------------------------------------------------------------------------
-- 4. INTERDICTION DE CHEVAUCHEMENT DE DEUX SÉANCES EN MÊME TEMPS
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.prevent_overlapping_sessions()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM public.sessions s
        WHERE s.id IS DISTINCT FROM NEW.id
          AND s.starts_at < NEW.ends_at
          AND s.ends_at > NEW.starts_at
          AND (s.teacher_id = NEW.teacher_id OR s.class_id = NEW.class_id)
    ) THEN
        RAISE EXCEPTION 'Conflit d''horaire : deux séances ne peuvent pas être programmées en même temps pour le même enseignant ou la même classe.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_overlapping_sessions ON public.sessions;
CREATE TRIGGER trg_prevent_overlapping_sessions
    BEFORE INSERT OR UPDATE OF teacher_id, class_id, starts_at, ends_at ON public.sessions
    FOR EACH ROW
    EXECUTE FUNCTION public.prevent_overlapping_sessions();
