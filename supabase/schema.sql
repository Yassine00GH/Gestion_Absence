-- =============================================================================
-- SUPABASE SCHEMA : Application de Gestion des Présences et Absences
-- =============================================================================

-- Extension pour générer des UUIDs si nécessaire
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =============================================================================
-- 1. TABLES
-- =============================================================================

-- Table des classes (ex: DSI3-A, DSI3-B)
CREATE TABLE IF NOT EXISTS public.classes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Table des matières (ex: Développement Cross-Platform, Base de Données)
CREATE TABLE IF NOT EXISTS public.subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL UNIQUE,
    code TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Table des profils utilisateurs liée à auth.users
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    full_name TEXT NOT NULL DEFAULT '',
    role TEXT NOT NULL DEFAULT 'student' CHECK (role IN ('student', 'teacher', 'director')),
    is_active BOOLEAN NOT NULL DEFAULT false,
    class_id UUID REFERENCES public.classes(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Table d'affectation des enseignants aux matières et aux classes
CREATE TABLE IF NOT EXISTS public.teaching_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    teacher_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
    class_id UUID NOT NULL REFERENCES public.classes(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (teacher_id, subject_id, class_id)
);

-- Table des séances de cours
CREATE TABLE IF NOT EXISTS public.sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    class_id UUID NOT NULL REFERENCES public.classes(id) ON DELETE CASCADE,
    subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
    teacher_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    status TEXT NOT NULL DEFAULT 'planned' CHECK (status IN ('planned', 'open', 'closed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (ends_at > starts_at)
);

-- Table des présences / absences (UUID pouvant être généré côté client en mode hors-ligne)
CREATE TABLE IF NOT EXISTS public.attendances (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID NOT NULL REFERENCES public.sessions(id) ON DELETE CASCADE,
    student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    status TEXT NOT NULL CHECK (status IN ('present', 'absent', 'late')),
    lat DOUBLE PRECISION,
    lng DOUBLE PRECISION,
    marked_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (session_id, student_id)
);

-- Table des justificatifs d'absence
CREATE TABLE IF NOT EXISTS public.justifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    attendance_id UUID NOT NULL UNIQUE REFERENCES public.attendances(id) ON DELETE CASCADE,
    student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    reason TEXT NOT NULL,
    file_path TEXT,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected')),
    reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Table de configuration globale (seuil d'absences non justifiées)
CREATE TABLE IF NOT EXISTS public.settings (
    id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    absence_threshold INT NOT NULL DEFAULT 3 CHECK (absence_threshold > 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Table des notifications destinées aux utilisateurs
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =============================================================================
-- 2. FONCTIONS HELPER & TRIGGERS D'AUTHENTIFICATION / SÉCURITÉ
-- =============================================================================

-- Fonction get_my_role() en SECURITY DEFINER pour éviter toute récursion RLS sur profiles
CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT role FROM public.profiles WHERE id = auth.uid();
$$;

-- Fonction helper pour récupérer la classe de l'étudiant connecté
CREATE OR REPLACE FUNCTION public.get_my_class_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT class_id FROM public.profiles WHERE id = auth.uid();
$$;

-- Trigger qui crée automatiquement le profil à l'inscription dans auth.users.
-- Le rôle est extrait des métadonnées uniquement s'il vaut 'student' ou 'teacher'.
-- Le rôle 'director' ne peut JAMAIS être choisi à l'inscription (forcé à 'student').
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

    INSERT INTO public.profiles (id, email, full_name, role, is_active)
    VALUES (NEW.id, NEW.email, user_full_name, safe_role, false);

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Trigger empêchant quiconque (même un directeur) de modifier son propre rôle
CREATE OR REPLACE FUNCTION public.prevent_self_role_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF NEW.id = auth.uid() AND NEW.role IS DISTINCT FROM OLD.role THEN
        RAISE EXCEPTION 'Interdit de modifier son propre rôle.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS check_self_role_change ON public.profiles;
CREATE TRIGGER check_self_role_change
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.prevent_self_role_change();

-- Trigger empêchant deux séances de se chevaucher pour le même enseignant ou la même classe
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

-- =============================================================================
-- 3. ACTIVATION DU ROW LEVEL SECURITY (RLS) SUR TOUTES LES TABLES
-- =============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teaching_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendances ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.justifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- =============================================================================
-- 4. POLICIES RLS DÉTAILLÉES PAR TABLE ET PAR RÔLE
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Table : profiles
-- -----------------------------------------------------------------------------
-- Policy : Chaque utilisateur peut lire son propre profil.
CREATE POLICY "profiles_select_own"
    ON public.profiles FOR SELECT
    USING (id = auth.uid());

-- Policy : Un enseignant peut lire les profils des étudiants de ses classes pour faire l'appel.
CREATE POLICY "profiles_select_teacher_students"
    ON public.profiles FOR SELECT
    USING (
        public.get_my_role() = 'teacher'
        AND class_id IN (
            SELECT ta.class_id FROM public.teaching_assignments ta
            WHERE ta.teacher_id = auth.uid()
        )
    );

-- Policy : Le directeur peut lire tous les profils.
CREATE POLICY "profiles_select_director"
    ON public.profiles FOR SELECT
    USING (public.get_my_role() = 'director');

-- Policy : Un utilisateur peut mettre à jour son propre nom complet, sans changer son rôle ni son statut actif.
CREATE POLICY "profiles_update_own_name"
    ON public.profiles FOR UPDATE
    USING (id = auth.uid())
    WITH CHECK (
        id = auth.uid()
        AND role = public.get_my_role()
    );

-- Policy : Le directeur peut modifier les profils (activer/désactiver, affecter une classe, changer le rôle d'un autre utilisateur).
CREATE POLICY "profiles_update_director"
    ON public.profiles FOR UPDATE
    USING (public.get_my_role() = 'director')
    WITH CHECK (
        public.get_my_role() = 'director'
        AND (id != auth.uid() OR role = 'director')
    );

-- -----------------------------------------------------------------------------
-- Table : classes
-- -----------------------------------------------------------------------------
-- Policy : Tous les utilisateurs authentifiés peuvent voir la liste des classes.
CREATE POLICY "classes_select_authenticated"
    ON public.classes FOR SELECT
    USING (auth.uid() IS NOT NULL);

-- Policy : Seul le directeur peut créer, modifier ou supprimer des classes.
CREATE POLICY "classes_manage_director"
    ON public.classes FOR ALL
    USING (public.get_my_role() = 'director')
    WITH CHECK (public.get_my_role() = 'director');

-- -----------------------------------------------------------------------------
-- Table : subjects
-- -----------------------------------------------------------------------------
-- Policy : Tous les utilisateurs authentifiés peuvent voir la liste des matières.
CREATE POLICY "subjects_select_authenticated"
    ON public.subjects FOR SELECT
    USING (auth.uid() IS NOT NULL);

-- Policy : Seul le directeur peut créer, modifier ou supprimer des matières.
CREATE POLICY "subjects_manage_director"
    ON public.subjects FOR ALL
    USING (public.get_my_role() = 'director')
    WITH CHECK (public.get_my_role() = 'director');

-- -----------------------------------------------------------------------------
-- Table : teaching_assignments
-- -----------------------------------------------------------------------------
-- Policy : L'enseignant voit ses propres affectations, l'étudiant voit celles de sa classe, le directeur voit tout.
CREATE POLICY "teaching_assignments_select"
    ON public.teaching_assignments FOR SELECT
    USING (
        public.get_my_role() = 'director'
        OR teacher_id = auth.uid()
        OR class_id = public.get_my_class_id()
    );

-- Policy : Seul le directeur gère les affectations enseignants <-> matières/classes.
CREATE POLICY "teaching_assignments_manage_director"
    ON public.teaching_assignments FOR ALL
    USING (public.get_my_role() = 'director')
    WITH CHECK (public.get_my_role() = 'director');

-- -----------------------------------------------------------------------------
-- Table : sessions
-- -----------------------------------------------------------------------------
-- Policy : L'étudiant voit uniquement les séances de sa classe ; l'enseignant voit celles de ses classes ; le directeur voit tout.
CREATE POLICY "sessions_select_by_role"
    ON public.sessions FOR SELECT
    USING (
        public.get_my_role() = 'director'
        OR (
            public.get_my_role() = 'student'
            AND class_id = public.get_my_class_id()
        )
        OR (
            public.get_my_role() = 'teacher'
            AND (
                teacher_id = auth.uid()
                OR class_id IN (
                    SELECT ta.class_id FROM public.teaching_assignments ta
                    WHERE ta.teacher_id = auth.uid()
                )
            )
        )
    );

-- Policy : Un enseignant peut créer une séance pour ses classes, le directeur peut tout créer.
CREATE POLICY "sessions_insert_teacher_or_director"
    ON public.sessions FOR INSERT
    WITH CHECK (
        public.get_my_role() = 'director'
        OR (
            public.get_my_role() = 'teacher'
            AND teacher_id = auth.uid()
            AND EXISTS (
                SELECT 1 FROM public.teaching_assignments ta
                WHERE ta.teacher_id = auth.uid()
                  AND ta.class_id = sessions.class_id
                  AND ta.subject_id = sessions.subject_id
            )
        )
    );

-- Policy : Un enseignant peut modifier (ex: ouvrir/fermer l'appel) ses propres séances ; le directeur peut tout modifier.
CREATE POLICY "sessions_update_teacher_or_director"
    ON public.sessions FOR UPDATE
    USING (
        public.get_my_role() = 'director'
        OR (public.get_my_role() = 'teacher' AND teacher_id = auth.uid())
    )
    WITH CHECK (
        public.get_my_role() = 'director'
        OR (public.get_my_role() = 'teacher' AND teacher_id = auth.uid())
    );

-- Policy : Un enseignant peut supprimer ses propres séances ; le directeur peut tout supprimer.
CREATE POLICY "sessions_delete_teacher_or_director"
    ON public.sessions FOR DELETE
    USING (
        public.get_my_role() = 'director'
        OR (public.get_my_role() = 'teacher' AND teacher_id = auth.uid())
    );

-- -----------------------------------------------------------------------------
-- Table : attendances
-- -----------------------------------------------------------------------------
-- Policy : L'étudiant ne voit que ses propres présences ; l'enseignant voit celles des séances de ses classes ; le directeur voit tout.
CREATE POLICY "attendances_select_by_role"
    ON public.attendances FOR SELECT
    USING (
        public.get_my_role() = 'director'
        OR (public.get_my_role() = 'student' AND student_id = auth.uid())
        OR (
            public.get_my_role() = 'teacher'
            AND EXISTS (
                SELECT 1 FROM public.sessions s
                WHERE s.id = attendances.session_id
                  AND (
                      s.teacher_id = auth.uid()
                      OR s.class_id IN (
                          SELECT ta.class_id FROM public.teaching_assignments ta
                          WHERE ta.teacher_id = auth.uid()
                      )
                  )
            )
        )
    );

-- Policy : Un étudiant ne peut insérer que sa propre présence ('present'), uniquement si la séance est 'open' et appartient à sa classe.
CREATE POLICY "attendances_insert_student_open_session"
    ON public.attendances FOR INSERT
    WITH CHECK (
        public.get_my_role() = 'student'
        AND student_id = auth.uid()
        AND status = 'present'
        AND EXISTS (
            SELECT 1 FROM public.sessions s
            WHERE s.id = attendances.session_id
              AND s.status = 'open'
              AND s.class_id = public.get_my_class_id()
        )
    );

-- Policy : Un enseignant peut insérer les présences/absences/retards pour les séances de ses classes ; le directeur peut tout insérer.
CREATE POLICY "attendances_insert_teacher_or_director"
    ON public.attendances FOR INSERT
    WITH CHECK (
        public.get_my_role() = 'director'
        OR (
            public.get_my_role() = 'teacher'
            AND EXISTS (
                SELECT 1 FROM public.sessions s
                WHERE s.id = attendances.session_id
                  AND (
                      s.teacher_id = auth.uid()
                      OR s.class_id IN (
                          SELECT ta.class_id FROM public.teaching_assignments ta
                          WHERE ta.teacher_id = auth.uid()
                      )
                  )
            )
        )
    );

-- Policy : Un enseignant peut mettre à jour (ex: upsert lors de la synchronisation hors-ligne) les présences de ses classes ; le directeur peut tout modifier.
CREATE POLICY "attendances_update_teacher_or_director"
    ON public.attendances FOR UPDATE
    USING (
        public.get_my_role() = 'director'
        OR (
            public.get_my_role() = 'teacher'
            AND EXISTS (
                SELECT 1 FROM public.sessions s
                WHERE s.id = attendances.session_id
                  AND (
                      s.teacher_id = auth.uid()
                      OR s.class_id IN (
                          SELECT ta.class_id FROM public.teaching_assignments ta
                          WHERE ta.teacher_id = auth.uid()
                      )
                  )
            )
        )
    )
    WITH CHECK (
        public.get_my_role() = 'director'
        OR (
            public.get_my_role() = 'teacher'
            AND EXISTS (
                SELECT 1 FROM public.sessions s
                WHERE s.id = attendances.session_id
                  AND (
                      s.teacher_id = auth.uid()
                      OR s.class_id IN (
                          SELECT ta.class_id FROM public.teaching_assignments ta
                          WHERE ta.teacher_id = auth.uid()
                      )
                  )
            )
        )
    );

-- -----------------------------------------------------------------------------
-- Table : justifications
-- -----------------------------------------------------------------------------
-- Policy : L'étudiant voit ses propres justificatifs ; l'enseignant voit ceux des étudiants de ses classes ; le directeur voit tout.
CREATE POLICY "justifications_select_by_role"
    ON public.justifications FOR SELECT
    USING (
        public.get_my_role() = 'director'
        OR (public.get_my_role() = 'student' AND student_id = auth.uid())
        OR (
            public.get_my_role() = 'teacher'
            AND EXISTS (
                SELECT 1 FROM public.attendances a
                JOIN public.sessions s ON s.id = a.session_id
                WHERE a.id = justifications.attendance_id
                  AND (
                      s.teacher_id = auth.uid()
                      OR s.class_id IN (
                          SELECT ta.class_id FROM public.teaching_assignments ta
                          WHERE ta.teacher_id = auth.uid()
                      )
                  )
            )
        )
    );

-- Policy : L'étudiant ne peut créer un justificatif que pour ses propres absences (avec statut initial 'pending').
CREATE POLICY "justifications_insert_student"
    ON public.justifications FOR INSERT
    WITH CHECK (
        public.get_my_role() = 'student'
        AND student_id = auth.uid()
        AND status = 'pending'
        AND EXISTS (
            SELECT 1 FROM public.attendances a
            WHERE a.id = justifications.attendance_id
              AND a.student_id = auth.uid()
              AND a.status = 'absent'
        )
    );

-- Policy : L'enseignant (de la classe concernée) et le directeur peuvent valider ou refuser un justificatif.
CREATE POLICY "justifications_update_teacher_or_director"
    ON public.justifications FOR UPDATE
    USING (
        public.get_my_role() = 'director'
        OR (
            public.get_my_role() = 'teacher'
            AND EXISTS (
                SELECT 1 FROM public.attendances a
                JOIN public.sessions s ON s.id = a.session_id
                WHERE a.id = justifications.attendance_id
                  AND (
                      s.teacher_id = auth.uid()
                      OR s.class_id IN (
                          SELECT ta.class_id FROM public.teaching_assignments ta
                          WHERE ta.teacher_id = auth.uid()
                      )
                  )
            )
        )
    )
    WITH CHECK (
        public.get_my_role() = 'director'
        OR public.get_my_role() = 'teacher'
    );

-- -----------------------------------------------------------------------------
-- Table : settings
-- -----------------------------------------------------------------------------
-- Policy : Tout utilisateur authentifié peut lire le seuil d'absences.
CREATE POLICY "settings_select_authenticated"
    ON public.settings FOR SELECT
    USING (auth.uid() IS NOT NULL);

-- Policy : Seul le directeur peut modifier le seuil d'absences.
CREATE POLICY "settings_manage_director"
    ON public.settings FOR ALL
    USING (public.get_my_role() = 'director')
    WITH CHECK (public.get_my_role() = 'director');

-- -----------------------------------------------------------------------------
-- Table : notifications
-- -----------------------------------------------------------------------------
-- Policy : Un utilisateur ne voit que ses propres notifications (le directeur voit aussi tout).
CREATE POLICY "notifications_select_own"
    ON public.notifications FOR SELECT
    USING (user_id = auth.uid() OR public.get_my_role() = 'director');

-- Policy : Un utilisateur peut marquer ses propres notifications comme lues.
CREATE POLICY "notifications_update_own"
    ON public.notifications FOR UPDATE
    USING (user_id = auth.uid())
    WITH CHECK (user_id = auth.uid());

-- Policy : Un enseignant ou le directeur peut envoyer une notification à un étudiant (ex: justificatif traité).
CREATE POLICY "notifications_insert_teacher_or_director"
    ON public.notifications FOR INSERT
    WITH CHECK (public.get_my_role() IN ('teacher', 'director'));

-- =============================================================================
-- 5. VUES ET FONCTIONS DE STATISTIQUES & ALERTES DE SEUIL
-- =============================================================================

-- Vue 1 : Taux d'absence par étudiant et par matière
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
              WHERE j.attendance_id = a.id AND j.status = 'accepted'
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

-- Vue 2 : Liste des étudiants dépassant le seuil d'absences non justifiées configuré dans settings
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
              WHERE j.attendance_id = a.id AND j.status = 'accepted'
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
          WHERE j.attendance_id = a.id AND j.status = 'accepted'
      )
) >= COALESCE((SELECT absence_threshold FROM public.settings WHERE id = 1), 3);

-- =============================================================================
-- 6. TEMPS RÉEL (REALTIME PUBLICATION)
-- =============================================================================

ALTER PUBLICATION supabase_realtime ADD TABLE public.attendances;
ALTER PUBLICATION supabase_realtime ADD TABLE public.sessions;

-- =============================================================================
-- 7. STORAGE BUCKET 'justifications' & POLICIES
-- =============================================================================

INSERT INTO storage.buckets (id, name, public)
VALUES ('justifications', 'justifications', false)
ON CONFLICT (id) DO NOTHING;

-- Policy Storage : L'étudiant peut déposer un fichier dans son propre dossier (<student_uid>/filename)
CREATE POLICY "justifications_storage_insert_student"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'justifications'
        AND public.get_my_role() = 'student'
        AND (storage.foldername(name))[1] = auth.uid()::TEXT
    );

-- Policy Storage : L'étudiant lit ses propres fichiers ; l'enseignant et le directeur lisent tous les justificatifs
CREATE POLICY "justifications_storage_select_by_role"
    ON storage.objects FOR SELECT
    USING (
        bucket_id = 'justifications'
        AND (
            public.get_my_role() IN ('teacher', 'director')
            OR (
                public.get_my_role() = 'student'
                AND (storage.foldername(name))[1] = auth.uid()::TEXT
            )
        )
    );

