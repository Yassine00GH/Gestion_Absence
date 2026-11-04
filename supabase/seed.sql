-- =============================================================================
-- SUPABASE SEED : Données de test initiales (Classes, Matières, Seuil)
-- =============================================================================

-- Configuration par défaut (seuil de 3 absences non justifiées)
INSERT INTO public.settings (id, absence_threshold)
VALUES (1, 3)
ON CONFLICT (id) DO UPDATE SET absence_threshold = EXCLUDED.absence_threshold;

-- Classes de test
INSERT INTO public.classes (name)
VALUES
    ('DSI3-A'),
    ('DSI3-B'),
    ('RSI3-A')
ON CONFLICT (name) DO NOTHING;

-- Matières de test
INSERT INTO public.subjects (name, code)
VALUES
    ('Développement Cross-Platform (Flutter)', 'DEV-FLUT'),
    ('Architecture SOA & Services Web', 'ARC-SOA'),
    ('Sécurité Informatique', 'SEC-INFO'),
    ('Gestion de Projet Agile', 'GPA-SCRUM')
ON CONFLICT (name) DO NOTHING;

