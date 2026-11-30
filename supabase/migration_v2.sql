-- =============================================================================
-- MIGRATION V2 : RÉCLAMATIONS AVEC ESCALADE & TRAÇABILITÉ
-- Idempotent : Peut être exécuté plusieurs fois sans erreur.
-- =============================================================================

-- 1. MISE À JOUR DE LA TABLE JUSTIFICATIONS POUR L'ESCALADE
-- -----------------------------------------------------------------------------
-- Ajout des colonnes nécessaires aux réclamations et à l'arbitrage du directeur
ALTER TABLE public.justifications
    ADD COLUMN IF NOT EXISTS teacher_comment TEXT,
    ADD COLUMN IF NOT EXISTS director_comment TEXT,
    ADD COLUMN IF NOT EXISTS escalated_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS director_reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS director_reviewed_at TIMESTAMPTZ;

-- Modification de la contrainte CHECK sur status pour supporter l'escalade
ALTER TABLE public.justifications DROP CONSTRAINT IF EXISTS justifications_status_check;
ALTER TABLE public.justifications
    ADD CONSTRAINT justifications_status_check
    CHECK (status IN ('pending', 'accepted', 'rejected', 'escalated', 'director_accepted', 'director_rejected'));

-- 2. POLICIES RLS MISES À JOUR POUR L'ESCALADE
-- -----------------------------------------------------------------------------
-- Permettre à l'étudiant d'escalader un refus vers le directeur (UPDATE vers 'escalated')
DROP POLICY IF EXISTS "justifications_update_student_escalate" ON public.justifications;
CREATE POLICY "justifications_update_student_escalate"
    ON public.justifications FOR UPDATE
    USING (
        public.get_my_role() = 'student'
        AND student_id = auth.uid()
        AND status = 'rejected'
    )
    WITH CHECK (
        public.get_my_role() = 'student'
        AND student_id = auth.uid()
        AND status = 'escalated'
    );

-- Permettre au directeur de trancher en dernier ressort sur les réclamations escaladées
DROP POLICY IF EXISTS "justifications_update_director_arbitration" ON public.justifications;
CREATE POLICY "justifications_update_director_arbitration"
    ON public.justifications FOR UPDATE
    USING (
        public.get_my_role() = 'director'
    )
    WITH CHECK (
        public.get_my_role() = 'director'
    );

-- 3. MISE À JOUR DES VUES DE STATISTIQUES (considère justifiées les absences acceptées par prof ou directeur)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.student_subject_absence_stats
WITH (security_invoker = true)
AS
SELECT
    p.id AS student_id,
    p.full_name AS student_name,
    p.class_id,
    c.name AS class_name,
    sub.id AS subject_id,
    sub.name AS subject_name,
    COUNT(a.id) AS total_sessions,
    COUNT(a.id) FILTER (WHERE a.status = 'absent') AS absent_count,
    COUNT(a.id) FILTER (
        WHERE a.status = 'absent'
          AND NOT EXISTS (
              SELECT 1 FROM public.justifications j
              WHERE j.attendance_id = a.id
                AND j.status IN ('accepted', 'director_accepted')
          )
    ) AS unjustified_absent_count,
    CASE
        WHEN COUNT(a.id) = 0 THEN 0.0
        ELSE ROUND(
            (COUNT(a.id) FILTER (WHERE a.status = 'absent')::NUMERIC / COUNT(a.id)::NUMERIC) * 100.0,
            2
        )
    END AS absence_rate_percent
FROM public.profiles p
LEFT JOIN public.classes c ON c.id = p.class_id
JOIN public.attendances a ON a.student_id = p.id
JOIN public.sessions s ON s.id = a.session_id
JOIN public.subjects sub ON sub.id = s.subject_id
WHERE p.role = 'student'
GROUP BY p.id, p.full_name, p.class_id, c.name, sub.id, sub.name;

CREATE OR REPLACE VIEW public.students_above_absence_threshold
WITH (security_invoker = true)
AS
SELECT
    p.id AS student_id,
    p.full_name AS student_name,
    p.email AS student_email,
    p.class_id,
    c.name AS class_name,
    COUNT(a.id) FILTER (
        WHERE a.status = 'absent'
          AND NOT EXISTS (
              SELECT 1 FROM public.justifications j
              WHERE j.attendance_id = a.id
                AND j.status IN ('accepted', 'director_accepted')
          )
    ) AS unjustified_absences,
    COALESCE((SELECT absence_threshold FROM public.settings WHERE id = 1), 3) AS configured_threshold
FROM public.profiles p
LEFT JOIN public.classes c ON c.id = p.class_id
JOIN public.attendances a ON a.student_id = p.id
WHERE p.role = 'student'
GROUP BY p.id, p.full_name, p.email, p.class_id, c.name
HAVING COUNT(a.id) FILTER (
    WHERE a.status = 'absent'
      AND NOT EXISTS (
          SELECT 1 FROM public.justifications j
          WHERE j.attendance_id = a.id
            AND j.status IN ('accepted', 'director_accepted')
      )
) >= COALESCE((SELECT absence_threshold FROM public.settings WHERE id = 1), 3);



-- =============================================================================
-- 4. VALIDATION DES DÉCLARATIONS D'ASSIDUITÉ PAR L'ENSEIGNANT (PHASE 3)
-- =============================================================================
ALTER TABLE public.attendances
    ADD COLUMN IF NOT EXISTS validation_status TEXT NOT NULL DEFAULT 'validated'
    CHECK (validation_status IN ('auto_declared', 'validated', 'corrected')),
    ADD COLUMN IF NOT EXISTS validated_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS validated_at TIMESTAMPTZ;

-- =============================================================================
-- 5. JOURNAL D'AUDIT COMPLET ALIMENTÉ PAR TRIGGERS (PHASE 2)
-- =============================================================================
CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    actor_name TEXT,
    actor_role TEXT,
    action TEXT NOT NULL, -- 'INSERT', 'UPDATE', 'DELETE'
    table_name TEXT NOT NULL,
    record_id UUID NOT NULL,
    old_data JSONB,
    new_data JSONB,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Index pour recherche rapide par date et table
CREATE INDEX IF NOT EXISTS idx_audit_logs_created_at ON public.audit_logs(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_table_record ON public.audit_logs(table_name, record_id);

-- Fonction de trigger d'audit exécutée en SECURITY DEFINER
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

    -- Description contextuelle plus précise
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

-- Triggers sur attendances et justifications
DROP TRIGGER IF EXISTS trg_audit_attendances ON public.attendances;
CREATE TRIGGER trg_audit_attendances
    AFTER INSERT OR UPDATE OR DELETE ON public.attendances
    FOR EACH ROW
    EXECUTE FUNCTION public.process_audit_trail();

DROP TRIGGER IF EXISTS trg_audit_justifications ON public.justifications;
CREATE TRIGGER trg_audit_justifications
    AFTER INSERT OR UPDATE OR DELETE ON public.justifications
    FOR EACH ROW
    EXECUTE FUNCTION public.process_audit_trail();

-- RLS sur audit_logs : SEUL le DIRECTEUR peut lire, aucune modification manuelle autorisée
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "audit_logs_select_director" ON public.audit_logs;
CREATE POLICY "audit_logs_select_director"
    ON public.audit_logs FOR SELECT
    USING (
        public.get_my_role() = 'director'
    );
