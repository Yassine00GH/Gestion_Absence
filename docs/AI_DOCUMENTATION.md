# Documentation IA — Méthodologie de Conception & Prompt Engineering

Ce document explique **comment ce projet a été réalisé, enrichi, débogué et testé avec l'aide de l'Intelligence Artificielle**, en détaillant la méthodologie suivie, les **prompts concrets** donnés à l'IA à chaque étape, les résultats techniques générés, ainsi que l'architecture de la **Mini-IA intégrée** dans l'application.

---

## 1. Approche Générale : Développement Assisté par IA (Human-in-the-Loop)

Le projet a suivi une démarche **itérative et contrôlée** :
1. **Expression claire d'un besoin métier ou d'un bug constaté en test réel** (sur smartphone Android ou Chrome).
2. **Formulation d'un prompt ciblé** (avec règles métier précises, captures d'écran ou messages d'erreur exacts).
3. **Analyse et implémentation multi-couches par l'IA** en respectant l'architecture du projet (**Clean Architecture** : Domain → Data → Presentation → SQL Supabase).
4. **Vérification systématique** : analyse statique (`flutter analyze`), suite de tests automatisés (**66 tests unitaires & widgets**), et validation manuelle sur appareil physique et navigateur Web.
5. **Versionnement propre sur GitHub** (exclusion stricte des clés `.env` via `.gitignore`).

```mermaid
flowchart LR
    U["Etudiant / Developpeur"] -->|"Prompt metier + Captures / Logs"| AI["Assistant IA (Antigravity / Gemini)"]
    AI -->|"Code Clean Architecture + SQL + Tests"| CODE["Projet Flutter & Supabase"]
    CODE -->|"flutter analyze & flutter test (66 tests)"| VERIF["Validation Automatique"]
    VERIF -->|"Deploiement Android & Chrome"| TEST["Test Reel sur Telephone / Web"]
    TEST -->|"Nouveau besoin ou bug detecte"| U
    VERIF -->|"git commit & push (sans .env)"| GH["Depot GitHub"]
```

---

## 2. Journal Détaillé des Prompts & Réalisations (Étape par Étape)

### Étape 1 — Lancement rapide et configuration de l'environnement
- **Contexte** : Reprise d'une base Flutter existante configurée avec les chemins SDK d'une autre machine.
- **Prompt donné à l'IA** :
  > *« Runner ce projet, faites ça rapidement. »*
- **Actions réalisées par l'IA** :
  - Détection automatique de l'environnement (`flutter doctor`, `flutter emulators`).
  - Correction de `android/local.properties` vers les chemins locaux (`C:\Users\MSI\AppData\Local\Android\sdk` et `C:\flutter`).
  - Installation des dépendances (`flutter pub get`), lancement de l'émulateur Android `Medium_Phone`, compilation de l'APK debug et démarrage de l'application.

---

### Étape 2 — Création d'une base Supabase personnelle & Diagnostic Auth
- **Contexte** : Le projet initial pointait vers le projet Supabase d'une autre personne ; lors des tests d'inscription, les comptes n'apparaissaient pas correctement.
- **Prompts donnés à l'IA** :
  > *« Ce projet est de mon amie donc je n'ai pas de base dans Supabase, ce que je dois faire ? »*
  > *« J'ai relié avec Supabase, lorsque je fais inscription les données ne s'envoient pas ? »*
- **Actions réalisées par l'IA** :
  - Guide précis d'initialisation dans l'ordre exact : `supabase/schema.sql` → `supabase/migration_v2.sql` → `supabase/seed.sql`.
  - Diagnostic réseau en direct sur le téléphone (`adb`) et sur l'API REST/Auth Supabase : détection du paramètre `"mailer_autoconfirm": false` (*Confirm email* activé empêchant l'ouverture de session immédiate et déclenchant les limites SMTP du plan gratuit).
  - Résolution immédiate par désactivation de *Confirm email* dans **Authentication → Providers → Email**.

---

### Étape 3 — Scénario de test complet pour découvrir les manques métier
- **Prompt donné à l'IA** :
  > *« Donner moi un scénario de test complet pour tester tout. »*
- **Résultat** :
  - Plan de test structuré couvrant les 3 rôles (Directeur, Enseignant, Étudiant), Temps Réel, Mode Hors-Ligne, Export CSV, Justificatifs, Escalade et Audit.
  - L'exécution de ce scénario sur smartphone a permis d'identifier **4 évolutions métier majeures** et **4 bugs d'affichage UI** (overflows).

---

### Étape 4 — Nouvelles règles métier + Correction des bugs d'affichage (Prompt multimodal)
- **Prompt donné à l'IA** *(accompagné de 4 captures d'écran montrant les overflows exacts)* :
  > *« J'ai testé l'application, j'ai des choses à modifier et à ajouter :*
  > *- Chaque compte créé étudiant ou enseignant doit rester désactivé jusqu'à l'activation par le directeur (ne peuvent pas se connecter).*
  > *- Ajouter aussi l'absence de l'enseignant : il faut ajouter la justification de leur absence sinon il y aura une punition financière sur leur salaire (durée 24 heures).*
  > *- En tant qu'enseignant, il peut supprimer une séance déjà créée.*
  > *- Et pour l'affichage, régler ces bugs qui apparaissent dans l'affichage [4 captures jointes]. »*
- **Réalisations produites** :
  - **Migration SQL** `supabase/migration_v3.sql` (idempotente) + mise à jour de `schema.sql` :
    - `profiles.is_active` par défaut à `false` dans `handle_new_user()`.
    - Policy RLS `DELETE` sur `public.sessions` pour l'enseignant et le directeur.
    - Table `public.teacher_absences`, policies RLS & Storage, trigger d'audit et fonction RPC `apply_expired_teacher_absence_penalties()` appliquant automatiquement la retenue financière après 24h.
  - **Code Flutter Clean Architecture** :
    - Blocage de connexion + boîte de dialogue *« Compte en attente d'activation »* + filtre `En attente (N)` côté Directeur.
    - Écrans dédiés `DirectorTeacherAbsencesScreen` (signalement, montant DT, validation/refus, suivi total retenues) et `TeacherAbsencesScreen` (compte à rebours 24h + dépôt justificatif).
    - Suppression de séance avec boîte de confirmation côté Enseignant.
    - Correction des 4 overflows (`Expanded`, `isExpanded: true`, `TextOverflow.ellipsis`, `NavigationBar` compacte à libellés sur 1 ligne).

---

### Étape 5 — Conception et intégration d'une Mini-IA (Combo 1 + 2 + 3)
- **Prompts donnés à l'IA** :
  > *« Donner moi une proposition de mini AI dans ce projet. »*
  > *« Combo 1+2+3 faites ça rapidement. »*
- **Réalisations produites** (`lib/core/services/mini_ai_service.dart`) :
  1. **Score IA Prédictif de Risque d'Élimination (0–100 %)** : calculé à partir des absences non justifiées, du seuil critique et des pics par matière — affiché dans **Directeur → Stats** et sous forme de **Conseil IA** dans **Étudiant → Mes Absences**.
  2. **IA Anti-Fraude GPS (Formule de Haversine)** : compare les coordonnées GPS des auto-pointages étudiants à la position de référence de l'enseignant/salle (alerte rouge > 200 m, alerte orange si GPS absent sur auto-déclaration, badge vert si position vérifiée).
  3. **Assistant Chatbot IA Direction** (`DirectorAiAssistantScreen`) : bouton flottant `✨ Assistant IA` dans l'Espace Directeur.

---

### Étape 6 — Passage du Chatbot statique à une vraie IA Générative (Gemini API)
- **Contexte** : Le premier prototype de chatbot utilisait un moteur local à mots-clés, trop limité pour une conversation libre.
- **Prompts donnés à l'IA** :
  > *« Mais le chatbot est statique, ne fait pas interagir avec mes questions ?? »*
  > *« Voici le Gemini API key = ... »*
- **Réalisations produites** (`lib/core/services/llm_chat_service.dart`) :
  - Injection dynamique du **contexte complet temps réel Supabase** (classes, matières, affectations, étudiants, enseignants, comptes en attente, alertes, scores de risque IA, sanctions 24h) + **historique de conversation** (mémoire multi-tours).
  - Compatibilité **Google Gemini** (`gemini-3.1-flash-lite-preview`, `gemini-flash-lite-latest`, `gemini-3-flash-preview`, `gemini-3.8-flash`), **Groq** et **OpenRouter** avec bascule automatique vers le moteur local amélioré en cas de mode hors-ligne.
  - Stockage sécurisé de `GEMINI_API_KEY` dans `.env` (exclu de Git) + possibilité de configurer une clé directement depuis l'icône `⚙️` dans l'app.

---

### Étape 7 — Contrôle anti-chevauchement de deux séances
- **Prompt donné à l'IA** :
  > *« Deux séances ne peuvent pas être mises en même temps. Si le prof met deux séances en même temps un contrôle de saisie apparaît. Corrige ça et commiter le changement dans GitHub. »*
- **Réalisations produites** :
  - **Triple validation** :
    1. Contrôle de saisie immédiat en rouge directement dans la boîte de dialogue `Créer une séance` (sans la fermer).
    2. Vérification distante dans Supabase avant insertion (`teacher_id` **ou** `class_id` sur `starts_at < endsAt && ends_at > startsAt`).
    3. Trigger PostgreSQL `trg_prevent_overlapping_sessions` dans `migration_v3.sql` et `schema.sql`.
  - Ajout de 3 tests unitaires et widget dédiés.

---

### Étape 8 — Correction de l'ouverture des pièces jointes (PDF & Images)
- **Prompt donné à l'IA** :
  > *« Lorsque l'étudiant est marqué absent et envoie la pièce jointe de justification, l'enseignant voit la justification en attente mais lorsque je clique sur la pièce jointe fournie il n'ouvre pas. »*
- **Réalisations produites** :
  - Création du composant cliquable `AttachmentPreviewButton` (`lib/presentation/widgets/attachment_preview_button.dart`) déployé sur tous les écrans (Enseignant, Directeur Arbitrage, Absences Enseignants, Étudiant).
  - Aperçu d'images **en plein écran avec zoom** intégré (`InteractiveViewer`), ouverture de PDF dans le navigateur/lecteur natif (`url_launcher`), téléchargement/partage (`share_plus`), régénération automatique d'URL signée Supabase Storage, et génération d'un vrai PDF valide pour le bouton d'exemple.

---

### Étape 9 — Compatibilité Chrome (Flutter Web) & Débogage Xiaomi MIUI
- **Prompts donnés à l'IA** :
  > *« Je veux runner sur mon Chrome mais l'affichage je ne vois pas. »*
  > *« Failure [INSTALL_FAILED_USER_RESTRICTED: Install canceled by user] — c'est quoi cette erreur ? »*
- **Réalisations produites** :
  - Génération de la cible Web (`flutter create --platforms=web .`).
  - Adaptation Web (`kIsWeb`) : désactivation propre de `sqflite` sur navigateur (mode direct Supabase), remplacement de `dart:io HttpClient` par `package:http/http.dart` pour faire tourner Gemini IA sur Chrome Web.
  - Résolution du blocage MIUI (*Options développeur → Installer via USB*).

---

### Étape 10 — Modélisation UML & Préparation de la Soutenance
- **Prompts donnés à l'IA** :
  > *« Donner moi un scénario de test complet pour la présentation demain à mon prof. »*
  > *« Générer moi diagramme de classes, diagramme de séquence et diagramme utilisateur pour chaque rôle (Directeur, Enseignant et Étudiant). »*
- **Réalisations produites** :
  - Scénario de soutenance minuté (8 séquences + réponses aux questions techniques du jury).
  - 7 diagrammes UML Mermaid complets alignés sur le code réel ([docs/UML_DIAGRAMS.md](UML_DIAGRAMS.md)).

---

## 3. Architecture de la Mini-IA Intégrée dans l'Application

```mermaid
flowchart TB
    DB[("Supabase PostgreSQL + GPS")]

    subgraph AI_ENGINE["Couche Mini-IA (Flutter)"]
        M1["1. Score Predictif d'Elimination (0-100%)"]
        M2["2. Anti-Fraude GPS (Distance Haversine)"]
        M3["3. Assistant Direction (LlmChatService + Secours Local)"]
    end

    GEMINI["Google Gemini API (Multi-tours + Contexte Live)"]

    DB --> M1
    DB --> M2
    DB --> M3
    M3 -->|"En ligne (GEMINI_API_KEY)"| GEMINI
    GEMINI --> M3

    M1 --> UI_STAT["Directeur : Stats & Etudiant : Conseil IA"]
    M2 --> UI_CALL["Enseignant : Badges GPS sur Faire l'appel"]
    M3 --> UI_CHAT["Directeur : Chat Assistant IA & Brouillons"]
```

---

## 4. Bonnes Pratiques de Prompt Engineering Retenues

| Principe | Exemple concret appliqué dans ce projet | Bénéfice observé |
| :--- | :--- | :--- |
| **Itération par petits lots** | Séparer la base Supabase, les règles métier V3, la Mini-IA, puis la compatibilité Web | Zéro régression, commits propres et lisibles |
| **Prompts avec preuves visuelles / logs** | Joindre les 4 captures d'overflow et le message exact `INSTALL_FAILED_USER_RESTRICTED` | Diagnostic immédiat sans tâtonnement |
| **Spécification de règles métier strictes** | *« Compte désactivé jusqu'à activation Directeur »*, *« 24h sinon sanction financière »*, *« Pas 2 séances en même temps »* | Double protection UI + Backend/SQL |
| **Vérification critique des sorties IA** | Identifier que le chatbot V1 était statique puis demander une vraie connexion LLM | Passage d'une démo simulée à une vraie IA interactive |
| **Validation automatisée systématique** | Exiger `flutter analyze` (0 warning) et `flutter test` (**66/66 tests verts**) avant chaque push | Fiabilité maximale le jour de la soutenance |
| **Sécurité des secrets** | Conserver Supabase & Gemini keys uniquement dans `.env` (ignoré par Git) | Dépôt GitHub propre et sécurisé |
