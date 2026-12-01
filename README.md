# Projet Absence — Application Mobile Multiplateforme de Gestion des Présences

Application mobile cross-platform (Android, iOS, Web) développée en **Flutter** avec backend **Supabase** (PostgreSQL, Authentification, Realtime, Storage, Row Level Security) et mode **Offline-First** (SQLite local).

---

## 📋 Table des matières

1. [Aperçu & Architecture](#-aperçu--architecture)
2. [Fonctionnalités par Rôle](#-fonctionnalités-par-rôle)
3. [Mini-IA & Assistant Gemini](#-mini-ia--assistant-gemini)
4. [Documentation IA & Diagrammes UML](#-documentation-ia--diagrammes-uml)
5. [Stack Technique & Dépendances](#-stack-technique--dépendances)
6. [Installation & Configuration](#-installation--configuration)
7. [Configuration Supabase](#-configuration-supabase)
8. [Procédure de Création du Compte Directeur](#-procédure-de-création-du-compte-directeur)
9. [Guide de Test & Démonstration](#-guide-de-test--démonstration)
10. [Commandes de Validation & Tests Automatisés](#-commandes-de-validation--tests-automatisés)

---

## 🏛 Aperçu & Architecture

Le projet suit rigoureusement les principes de la **Clean Architecture** couplée à un pattern de gestion d'état réactif via **Provider** :

```
lib/
├── core/                         # Utilitaires globaux & services transversaux
│   ├── errors/                   # Failures & exceptions applicatives
│   ├── services/                 # LocalAttendanceService (SQLite), GeolocationService, SyncService, CsvExportService
│   └── theme/                    # Thème visuel Material 3
├── data/                         # Couche Données (Data Layer)
│   ├── datasources/remote/       # Clients Supabase v2 (Auth, Director, Teacher, Student, Justification)
│   ├── models/                   # Modèles de sérialisation JSON <-> Entités
│   └── repositories_impl/        # Implémentations concrètes des dépôts
├── domain/                       # Couche Métier pure (Domain Layer - sans dépendance Flutter)
│   ├── entities/                 # Entités métier (Profile, Session, Attendance, Justification, etc.)
│   └── repositories/             # Contrats abstraits des dépôts
└── presentation/                 # Couche Présentation UI & Gestion d'état
    ├── providers/                # AuthProvider, DirectorProvider, TeacherProvider, StudentProvider, JustificationProvider
    └── screens/                  # Écrans organisés par espace (auth, director, teacher, student)
```

### Principes Clés Respectés
- **Clean Architecture & TDD** : Développement test-first, **66 tests unitaires et widget** (`flutter test`) et analyse statique sans warning (`flutter analyze`).
- **Multiplateforme (Android & Chrome Web)** : Support natif Android (avec SQLite hors-ligne) et exécution fluide dans Chrome Web (`flutter run -d chrome`).
- **Activation sécurisée des comptes** : Tout nouveau compte étudiant ou enseignant reste désactivé (`is_active = false`) jusqu'à activation explicite par le Directeur.
- **Contrôle anti-chevauchement des séances** : Validation inline, vérification Supabase et trigger SQL empêchant deux séances simultanées pour le même enseignant ou la même classe.
- **Absences enseignants (24h & sanction financière)** : Suivi des absences enseignants avec compte à rebours de 24h pour justifier, sous peine de retenue financière automatique sur salaire.
- **Offline-First** : Enregistrement local immédiat dans SQLite (`local_attendances`) avec UUIDs clients et synchronisation automatique via `connectivity_plus`.
- **Géolocalisation & IA Anti-Fraude GPS** : Relevé GPS lors du pointage + détection automatique d'anomalies de distance (formule de Haversine).
- **Temps Réel (Realtime)** : Synchronisation instantanée du tableau d'appel enseignant via les flux PostgreSQL Supabase.
- **Sécurité RLS intégrale** : 100% des tables Supabase et le bucket Storage `justifications` sont protégés par des politiques Row Level Security (RLS) et des triggers d'audit.

---

## 🤖 Mini-IA & Assistant Gemini

- **Score IA Prédictif de Risque d'Élimination (0–100 %)** : affiché côté Directeur (`Stats`) et sous forme de **Conseil IA** côté Étudiant (`Mes Absences`).
- **IA Anti-Fraude GPS** : signale les pointages hors zone (> 200 m) ou sans GPS dans l'écran `Faire l'appel`.
- **Assistant IA Conversationnel (Directeur)** : connecté à l'API **Google Gemini** (ou Groq) avec contexte Supabase en direct + bascule automatique vers le moteur local hors-ligne.

---

## 📚 Documentation IA & Diagrammes UML

- **[Documentation IA & Prompt Engineering (`docs/AI_DOCUMENTATION.md`)](docs/AI_DOCUMENTATION.md)** : comment le projet a été conçu, testé, corrigé et enrichi étape par étape avec l'IA, incluant tous les prompts utilisés et l'architecture Mini-IA.
- **[Diagrammes UML Complets (`docs/UML_DIAGRAMS.md`)](docs/UML_DIAGRAMS.md)** : diagramme de classes global, diagrammes de cas d'utilisation et diagrammes de séquence pour chaque rôle (Directeur, Enseignant, Étudiant).

---

## 👥 Fonctionnalités par Rôle

### 1. 🎓 Espace Étudiant (`student`)
- **Inscription & Connexion** : Choix du rôle étudiant à l'inscription.
- **Emploi du temps & Présences** : Visualisation des séances du jour de sa classe.
- **Pointage en un clic** : Bouton *"Pointer ma présence"* actif uniquement lorsque l'enseignant a ouvert l'appel pour la séance.
- **Suivi des absences** : Onglet dédié avec taux global d'absence et répartition détaillée par matière.
- **Dépôt de justificatifs** : Formulaire de justificatif pour toute séance marquée absente avec motif textuel et pièce jointe facultative (stockée dans Supabase Storage `justifications`).
- **Centre de notifications** : Boîte de réception des notifications (décision sur justificatif accepté/rejeté).

### 2. 👨‍🏫 Espace Enseignant (`teacher`)
- **Gestion des séances** : Planification de séances par classe et matière affectée.
- **Faire l'appel (Roll Call)** :
  - Ouverture / Clôture de l'appel pour les étudiants.
  - Pointage manuel individuel : Présent (P), Absent (A), Retard (R).
  - Badge GPS des coordonnées de pointage.
  - Mise à jour en temps réel quand un étudiant pointe depuis son smartphone.
- **Gestion Hors-ligne** : Pointage sans réseau stocké en SQLite local avec badge d'attente et bouton de synchronisation manuelle.
- **Examen des justificatifs** : Écran dédié pour consulter, accepter ou refuser les justificatifs d'absence soumis par les étudiants avec notification automatique.
- **Export CSV** : Export instantané de l'appel de la séance au format CSV (conforme Excel français avec séparateur point-virgule) copié dans le presse-papiers et enregistré localement.

### 3. 👔 Espace Directeur (`director`)
- **Gestion des classes & matières** : Création et suppression des classes (ex: DSI3-A, DSI3-B) et matières.
- **Affectations pédagogiques** : Association d'un enseignant à une matière et une classe.
- **Gestion des comptes & étudiants** :
  - Activation / désactivation des comptes utilisateurs.
  - Affectation des étudiants à leurs classes respectives.
  - Changement de rôle (Promotion étudiant <-> enseignant).
- **Statistiques & Alertes de Seuil critiques** :
  - Configuration dynamique du seuil d'absences non justifiées (par défaut 3).
  - Détection automatique et affichage des étudiants en dépassement de seuil via la vue SQL `students_above_absence_threshold`.
  - Vue d'ensemble du taux d'absence moyen par classe et matière.

---

## 🛠 Stack Technique & Dépendances

| Catégorie | Outil / Package | Version |
| :--- | :--- | :--- |
| **Framework** | Flutter SDK | ^3.12.2+ |
| **Backend & Base** | Supabase Flutter | ^2.8.0 |
| **Gestion d'état** | Provider | ^6.1.2 |
| **Base Locale** | SQFlite & sqflite_common_ffi | ^2.4.1 |
| **Variables d'environnement** | flutter_dotenv | ^5.2.1 |
| **Géolocalisation** | Geolocator | ^13.0.2 |
| **Réseau & Sync** | Connectivity Plus | ^6.1.0 |
| **Dates & Formats** | Intl | ^0.20.2 |
| **Identifiants uniques** | UUID | ^4.5.1 |
| **Tests** | Mocktail & flutter_test | ^1.0.4 |

---

## 🚀 Installation & Configuration

### 1. Prérequis
- Flutter SDK (version 3.22 ou supérieure)
- Android Studio ou VS Code avec émulateurs Android configurés
- Un projet Supabase actif

### 2. Cloner le projet et installer les dépendances
```bash
git clone <url-du-depot>
cd projet_absence
flutter pub get
```

### 3. Variables d'environnement (`.env`)
Créez un fichier `.env` à la racine du projet (déjà ignoré par `.gitignore`) contenant vos clés d'API Supabase :

```env
SUPABASE_URL=https://<votre-id-projet>.supabase.co
SUPABASE_ANON_KEY=<votre-cle-anon-publique>
```

> **Important** : Ne stockez jamais la clé `service_role` dans l'application mobile.

---

## 🗄 Configuration Supabase

1. Connectez-vous à votre tableau de bord **Supabase**.
2. Rendez-vous dans le menu **SQL Editor**.
3. Exécutez le script complet présent dans :
   `supabase/schema.sql`
   *(Crée les tables, types énumérés, triggers de sécurité, fonctions stockées, vues d'alertes et politiques RLS).*
4. Exécutez le script d'initialisation :
   `supabase/seed.sql`
   *(Insère les classes, matières et configuration de seuil initiale).*
5. Rendez-vous dans **Storage** :
   - Vérifiez que le bucket `justifications` est créé (privé).
   - Les politiques RLS pour le stockage sont incluses dans `supabase/schema.sql`.

---

## 🔑 Procédure de Création du Compte Directeur

Pour des raisons strictes de sécurité, **le rôle Directeur ne peut jamais être sélectionné à l'inscription** dans l'application mobile.

Pour configurer votre compte directeur :

1. Ouvrez l'application et cliquez sur **S'inscrire**.
2. Créez un compte avec votre adresse email (ex: `directeur@iset.tn`) en choisissant n'importe quel rôle (ex: Enseignant).
3. Connectez-vous à votre console **Supabase** -> **SQL Editor**.
4. Exécutez la commande suivante en remplaçant par votre email :

```sql
UPDATE public.profiles
SET role = 'director'
WHERE email = 'directeur@iset.tn';
```

5. Reconnectez-vous dans l'application : vous serez automatiquement redirigé vers l'**Espace Directeur**.

---

## 🧪 Guide de Test & Démonstration

### Scénario 1 : Démonstration Temps Réel (2 Émulateurs)
1. Lancez deux émulateurs Android (ou un émulateur et un appareil physique).
2. Sur le device 1 : Connectez-vous en tant qu'**Enseignant**, ouvrez une séance et cliquez sur *"Ouvrir l'appel"*.
3. Sur le device 2 : Connectez-vous en tant qu'**Étudiant** de la même classe.
4. L'étudiant clique sur *"Pointer ma présence"*.
5. **Résultat observé** : Sur l'écran de l'enseignant, le compteur des présents s'incrémente immédiatement et le pointage de l'étudiant passe au vert en direct, sans aucun rafraîchissement manuel !

### Scénario 2 : Pointage Hors-Ligne (Offline-First) & Synchronisation
1. Sur le device enseignant, activez le **Mode Avion**.
2. Réalisez des pointages d'étudiants (P / A / R).
3. Un bandeau d'alerte orange apparaît avec le nombre d'enregistrements en attente (`X présence(s) non synchronisée(s)`).
4. Désactivez le mode avion.
5. Dès que la connexion est rétablie, les présences sont automatiquement envoyées à Supabase et le bandeau repasse à zéro.

### Scénario 3 : Relevé GPS
1. Lors du pointage par l'étudiant ou l'enseignant, les coordonnées GPS latitude/longitude sont enregistrées.
2. Les coordonnées s'affichent sous forme de badge discret sur la ligne d'appel de l'étudiant.
3. Si la géolocalisation est désactivée ou refusée, l'application reste fonctionnelle et enregistre `null` sans jamais crasher.

### Scénario 4 : Justificatif d'absence & Notification
1. L'étudiant consulte l'onglet *"Justificatifs"*.
2. Il sélectionne une absence, renseigne un motif (ex: *Certificat médical*) et soumet.
3. L'enseignant accède à l'écran *"Justificatifs en attente"*, consulte la demande et clique sur *"Accepter"*.
4. L'étudiant reçoit une notification dans son centre de notifications confirmant la validation.

### Scénario 5 : Alertes de Seuil & Export CSV
1. **Directeur** : Accédez à l'onglet *"Stats & Alertes"*. Si un étudiant totalise $\ge 3$ absences non justifiées, une carte d'alerte rouge s'affiche.
2. Cliquez sur *"Modifier le seuil"* pour ajuster la sensibilité (ex: 5 absences).
3. **Enseignant** : Dans l'écran d'appel, cliquez sur l'icône d'export CSV dans l'AppBar. Le fichier CSV est généré, copié dans le presse-papiers et prêt à être partagé.

---

## 🔬 Commandes de Validation & Tests Automatisés

Pour exécuter la suite de tests automatisés (39 tests unitaires et widget couvrant 100% des cas d'usage) :

```bash
# Exécution de la suite complète de tests
flutter test

# Analyse statique du code (zéro warning attendu)
flutter analyze
```

---

## 📦 Historique des Commits Recommandé

Pour enregistrer vos modifications étape par étape dans Git, vous pouvez exécuter la séquence suivante :

```bash
# 1. Phase 0 : Setup, Database schema & CI pipeline
git add pubspec.yaml .env.example .github/ android/ supabase/ lib/core/
git commit -m "chore: setup project structure, supabase schema, CI pipeline and core utilities"

# 2. Phase 1 : Authentification & Routage par Rôle
git add lib/domain/entities/user_role.dart lib/domain/entities/profile.dart lib/domain/repositories/auth_repository.dart lib/data/models/profile_model.dart lib/data/datasources/remote/auth_remote_datasource.dart lib/data/repositories_impl/auth_repository_impl.dart lib/presentation/providers/auth_provider.dart lib/presentation/screens/auth/ test/unit/auth_provider_test.dart test/widget/auth_screens_test.dart
git commit -m "feat(auth): implement authentication, role-based routing and login/register screens"

# 3. Phase 2 : Espace Directeur
git add lib/domain/entities/class_entity.dart lib/domain/entities/subject_entity.dart lib/domain/entities/teaching_assignment_entity.dart lib/domain/repositories/director_repository.dart lib/data/models/class_model.dart lib/data/models/subject_model.dart lib/data/models/teaching_assignment_model.dart lib/data/datasources/remote/director_remote_datasource.dart lib/data/repositories_impl/director_repository_impl.dart lib/presentation/providers/director_provider.dart lib/presentation/screens/director/ test/unit/director_provider_test.dart test/widget/director_screens_test.dart
git commit -m "feat(director): add director workspace for managing classes, subjects, assignments and accounts"

# 4. Phase 3 : Espace Enseignant & Appel
git add lib/domain/entities/session_entity.dart lib/domain/entities/attendance_entity.dart lib/domain/repositories/teacher_repository.dart lib/data/models/session_model.dart lib/data/models/attendance_model.dart lib/data/datasources/remote/teacher_remote_datasource.dart lib/data/repositories_impl/teacher_repository_impl.dart lib/presentation/providers/teacher_provider.dart lib/presentation/screens/teacher/ test/unit/teacher_provider_test.dart test/widget/teacher_screens_test.dart
git commit -m "feat(teacher): add session scheduling and roll call interface with live counters"

# 5. Phase 4 : Espace Étudiant & Temps Réel
git add lib/domain/entities/student_subject_stat_entity.dart lib/domain/repositories/student_repository.dart lib/data/models/student_subject_stat_model.dart lib/data/datasources/remote/student_remote_datasource.dart lib/data/repositories_impl/student_repository_impl.dart lib/presentation/providers/student_provider.dart lib/presentation/screens/student/ test/unit/student_provider_test.dart test/widget/student_screens_test.dart
git commit -m "feat(student): add timetable, presence check-in, statistics and realtime attendance stream"

# 6. Phase 5 : Mode Hors-Ligne & Géolocalisation
git add lib/core/services/local_attendance_service.dart lib/core/services/geolocation_service.dart lib/core/services/sync_service.dart test/unit/local_attendance_service_test.dart test/unit/geolocation_service_test.dart test/unit/sync_service_test.dart
git commit -m "feat(offline): implement sqflite offline queue, reconnect auto-sync and gps location recording"

# 7. Phase 6 : Justificatifs & Notifications
git add lib/domain/entities/justification_entity.dart lib/domain/entities/app_notification_entity.dart lib/domain/repositories/justification_repository.dart lib/data/models/justification_model.dart lib/data/models/app_notification_model.dart lib/data/datasources/remote/justification_remote_datasource.dart lib/data/repositories_impl/justification_repository_impl.dart lib/presentation/providers/justification_provider.dart lib/presentation/screens/teacher/teacher_justifications_screen.dart test/unit/justification_provider_test.dart test/widget/justification_screens_test.dart
git commit -m "feat(justifications): add justification submission, storage upload, review flow and notifications"

# 8. Phase 7 : Statistiques Directeur, Alertes Seuil & Export CSV
git add lib/domain/entities/threshold_alert_entity.dart lib/data/models/threshold_alert_model.dart lib/core/services/csv_export_service.dart test/unit/stats_and_export_test.dart
git commit -m "feat(stats): add director threshold alerts, global statistics tab and teacher csv export"

# 9. Phase 8 : Finition, Documentation & Nettoyage
git add README.md
git commit -m "docs: finalize comprehensive documentation, demo checklist and user guide"
```
