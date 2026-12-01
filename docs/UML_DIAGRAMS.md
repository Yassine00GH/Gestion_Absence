# Diagrammes UML — Application de Gestion des Présences & Absences

Ce document regroupe l'ensemble des diagrammes UML alignés exactement sur l'architecture réelle du projet **Flutter + Supabase + SQLite + Mini-IA** :

1. **Diagramme de Classes Global**
2. **Diagrammes de Cas d'Utilisation (Utilisateur)** par rôle : Directeur, Enseignant, Étudiant
3. **Diagrammes de Séquence** par rôle : Directeur, Enseignant, Étudiant

---

## 1. Diagramme de Classes Global

```mermaid
classDiagram
    direction TB

    class UserRole {
        <<enumeration>>
        student
        teacher
        director
    }

    class Profile {
        +UUID id
        +String email
        +String fullName
        +UserRole role
        +bool isActive
        +UUID classId
    }

    class ClassEntity {
        +UUID id
        +String name
    }

    class SubjectEntity {
        +UUID id
        +String name
        +String code
    }

    class TeachingAssignmentEntity {
        +UUID id
        +UUID teacherId
        +UUID subjectId
        +UUID classId
    }

    class SessionEntity {
        +UUID id
        +UUID classId
        +UUID subjectId
        +UUID teacherId
        +DateTime startsAt
        +DateTime endsAt
        +String status
        +isOpen() bool
        +isClosed() bool
    }

    class AttendanceEntity {
        +UUID id
        +UUID sessionId
        +UUID studentId
        +String status
        +double lat
        +double lng
        +String validationStatus
        +UUID markedBy
        +UUID validatedBy
        +DateTime validatedAt
        +DateTime createdAt
    }

    class JustificationEntity {
        +UUID id
        +UUID attendanceId
        +UUID studentId
        +String reason
        +String filePath
        +String status
        +String teacherComment
        +String directorComment
        +DateTime escalatedAt
        +DateTime createdAt
        +canEscalate() bool
    }

    class TeacherAbsenceEntity {
        +UUID id
        +UUID teacherId
        +UUID sessionId
        +DateTime absenceDate
        +DateTime deadlineAt
        +String status
        +String justificationReason
        +String justificationFilePath
        +String directorComment
        +double penaltyAmount
        +bool penaltyApplied
        +canTeacherJustify() bool
        +isPenalized() bool
    }

    class AppNotificationEntity {
        +UUID id
        +UUID userId
        +String title
        +String body
        +bool isRead
        +DateTime createdAt
    }

    class AuditLogEntity {
        +UUID id
        +UUID actorId
        +String actorName
        +String actorRole
        +String action
        +String tableName
        +UUID recordId
        +Json oldData
        +Json newData
        +String description
        +DateTime createdAt
    }

    class Settings {
        +int id
        +int absenceThreshold
        +DateTime updatedAt
    }

    class MiniAiService {
        +predictStudentRisks() List
        +predictPersonalInsight() PersonalAiInsight
        +calculateDistanceMeters() double
        +analyzeSessionAnomalies() SessionFraudReport
        +answerDirectorQuery() AiAssistantReply
    }

    class LlmChatService {
        +detectProvider(apiKey) LlmProvider
        +buildInstitutionContext() String
        +sendMessage() LlmChatResponse
    }

    Profile --> UserRole : possede
    ClassEntity "0..1" <-- "0..*" Profile : appartient a
    Profile "1" <-- "0..*" TeachingAssignmentEntity : enseigne
    SubjectEntity "1" <-- "0..*" TeachingAssignmentEntity : concerne
    ClassEntity "1" <-- "0..*" TeachingAssignmentEntity : affectee a
    ClassEntity "1" <-- "0..*" SessionEntity : planifiee pour
    SubjectEntity "1" <-- "0..*" SessionEntity : porte sur
    Profile "1" <-- "0..*" SessionEntity : animee par
    SessionEntity "1" *-- "0..*" AttendanceEntity : contient
    Profile "1" <-- "0..*" AttendanceEntity : pointe
    AttendanceEntity "1" *-- "0..1" JustificationEntity : justifiee par
    Profile "1" <-- "0..*" JustificationEntity : soumet
    Profile "1" <-- "0..*" TeacherAbsenceEntity : concerne enseignant
    SessionEntity "0..1" <-- "0..*" TeacherAbsenceEntity : liee a
    Profile "1" <-- "0..*" AppNotificationEntity : recoit
    Profile "0..1" <-- "0..*" AuditLogEntity : acteur
    MiniAiService ..> AttendanceEntity : analyse GPS
    MiniAiService ..> Settings : utilise seuil
    LlmChatService ..> MiniAiService : secours local
```

---

## 2. Diagrammes de Cas d'Utilisation (par Rôle)

### 2.1. Cas d'Utilisation — Rôle Directeur

```mermaid
flowchart LR
    DIR(["Directeur"])

    subgraph SYS_DIR["Espace Directeur - Administration, Arbitrage & IA"]
        UC_D1(["Se connecter / Se deconnecter"])
        UC_D2(["Gerer les classes et matieres"])
        UC_D3(["Gerer les affectations enseignants"])
        UC_D4(["Activer ou desactiver les comptes en attente"])
        UC_D5(["Affecter un etudiant a une classe et changer les roles"])
        UC_D6(["Consulter l'emploi du temps et les feuilles d'emargement"])
        UC_D7(["Arbitrer les reclamations etudiantes escaladees"])
        UC_D8(["Visualiser les pieces jointes PDF et images"])
        UC_D9(["Signaler une absence enseignant avec delai 24h"])
        UC_D10(["Valider ou refuser un justificatif enseignant / Appliquer retenue salaire"])
        UC_D11(["Configurer le seuil critique et consulter Stats et Alertes"])
        UC_D12(["Consulter les predictions IA de risque d'elimination"])
        UC_D13(["Interroger l'Assistant IA Gemini et generer des avertissements"])
        UC_D14(["Consulter le Journal d'audit immuable"])
    end

    DIR --> UC_D1
    DIR --> UC_D2
    DIR --> UC_D3
    DIR --> UC_D4
    DIR --> UC_D5
    DIR --> UC_D6
    DIR --> UC_D7
    UC_D7 -.->|include| UC_D8
    DIR --> UC_D9
    DIR --> UC_D10
    UC_D10 -.->|include| UC_D8
    DIR --> UC_D11
    DIR --> UC_D12
    DIR --> UC_D13
    DIR --> UC_D14
```

---

### 2.2. Cas d'Utilisation — Rôle Enseignant

```mermaid
flowchart LR
    ENS(["Enseignant"])

    subgraph SYS_ENS["Espace Enseignant - Seances, Appel & Justificatifs"]
        UC_T1(["S'inscrire en attente d'activation / Se connecter"])
        UC_T2(["Planifier une seance avec controle anti-chevauchement"])
        UC_T3(["Supprimer une seance deja creee"])
        UC_T4(["Ouvrir et cloturer l'appel d'une seance"])
        UC_T5(["Pointer P / A / R en Temps Reel ou Hors-Ligne SQLite"])
        UC_T6(["Valider les auto-declarations et verifier l'IA Anti-Fraude GPS"])
        UC_T7(["Synchroniser automatiquement les pointages hors-ligne"])
        UC_T8(["Exporter et partager la feuille d'appel en CSV"])
        UC_T9(["Consulter et ouvrir les pieces jointes des justificatifs etudiants"])
        UC_T10(["Accepter ou refuser un justificatif avec motif"])
        UC_T11(["Consulter ses propres absences et le compte a rebours 24h"])
        UC_T12(["Deposer un justificatif sous 24h pour eviter la retenue salaire"])
        UC_T13(["Consulter ses notifications"])
    end

    ENS --> UC_T1
    ENS --> UC_T2
    ENS --> UC_T3
    ENS --> UC_T4
    ENS --> UC_T5
    UC_T5 -.->|extend| UC_T7
    ENS --> UC_T6
    ENS --> UC_T8
    ENS --> UC_T9
    ENS --> UC_T10
    UC_T10 -.->|include| UC_T9
    ENS --> UC_T11
    ENS --> UC_T12
    ENS --> UC_T13
```

---

### 2.3. Cas d'Utilisation — Rôle Étudiant

```mermaid
flowchart LR
    ETU(["Etudiant"])

    subgraph SYS_ETU["Espace Etudiant - Presences, Absences & Reclamations"]
        UC_S1(["S'inscrire en attente d'activation / Se connecter"])
        UC_S2(["Consulter son emploi du temps Jour et Semaine"])
        UC_S3(["Pointer sa presence sur une seance ouverte avec GPS"])
        UC_S4(["Consulter son taux d'absence global et par matiere"])
        UC_S5(["Consulter son Conseil et Score de Risque IA personnalise"])
        UC_S6(["Deposer un justificatif d'absence avec piece jointe PDF ou Image"])
        UC_S7(["Visualiser ses pieces jointes et le statut de ses demandes"])
        UC_S8(["Contester un refus enseignant aupres du Directeur"])
        UC_S9(["Consulter ses notifications et les marquer comme lues"])
    end

    ETU --> UC_S1
    ETU --> UC_S2
    ETU --> UC_S3
    ETU --> UC_S4
    ETU --> UC_S5
    ETU --> UC_S6
    ETU --> UC_S7
    ETU --> UC_S8
    ETU --> UC_S9
```

---

## 3. Diagrammes de Séquence (par Rôle)

### 3.1. Diagramme de Séquence — Rôle Directeur

```mermaid
sequenceDiagram
    actor Dir as Directeur
    participant App as App Flutter
    participant Supa as Supabase DB & Storage
    participant AI as Gemini / Mini-IA

    Note over Dir,Supa: 1. Activation d'un compte en attente
    Dir->>App: Ouvre onglet Comptes -> Filtre En attente
    App->>Supa: SELECT profiles
    Supa-->>App: Liste des comptes (is_active = false)
    Dir->>App: Active le compte et affecte une classe
    App->>Supa: UPDATE profiles SET is_active = true, class_id = ...
    Supa-->>App: Compte active

    Note over Dir,Supa: 2. Gestion absence enseignant (delai 24h & sanction salaire)
    Dir->>App: Signaler absence enseignant (montant DT)
    App->>Supa: INSERT teacher_absences (deadline_at = now + 24h)
    App->>Supa: INSERT notifications (alerte 24h a l'enseignant)
    Supa-->>App: Absence enregistree + trace audit_logs
    alt Delai 24h expire sans justificatif
        App->>Supa: RPC apply_expired_teacher_absence_penalties()
        Supa-->>App: status = penalized, penalty_applied = true + notification
    else Justificatif recu sous 24h
        Dir->>App: Ouvre piece jointe -> Accepter ou Refuser
        App->>Supa: UPDATE teacher_absences + INSERT notifications
    end

    Note over Dir,Supa: 3. Arbitrage d'une reclamation etudiante escaladee
    Dir->>App: Onglet Arbitrage -> Voir piece jointe
    App->>Supa: createSignedUrl(bucket justifications)
    Supa-->>App: URL signee -> Apercu image ou PDF
    Dir->>App: Accepter ou Rejeter definitivement
    App->>Supa: UPDATE justifications (director_accepted / director_rejected)
    App->>Supa: INSERT notifications (etudiant informe) + trigger audit_logs

    Note over Dir,AI: 4. Assistant IA Direction (Gemini + secours local)
    Dir->>App: Pose une question libre dans Assistant IA
    App->>AI: Envoie contexte temps reel Supabase + historique chat
    alt API Gemini disponible
        AI-->>App: Reponse conversationnelle personnalisee
    else Hors-ligne ou erreur reseau
        App->>App: Bascule automatique MiniAiService local
    end
    App-->>Dir: Affiche reponse / brouillon d'avertissement copiable
```

---

### 3.2. Diagramme de Séquence — Rôle Enseignant

```mermaid
sequenceDiagram
    actor Ens as Enseignant
    participant App as App Flutter
    participant GPS as Geolocator & Mini-IA
    participant SQL as SQLite Local
    participant Supa as Supabase DB & Storage

    Note over Ens,Supa: 1. Creation d'une seance avec controle anti-chevauchement
    Ens->>App: Clique Nouvelle seance (Matiere, Classe, Date, Heures)
    App->>App: Verifie conflit local dans TeacherProvider
    alt Chevauchement detecte
        App-->>Ens: Controle de saisie rouge (Conflit d'horaire)
    else Creneau libre en local
        App->>Supa: Verification conflit enseignant/classe + INSERT sessions
        alt Conflit detecte en base ou trigger SQL
            Supa-->>App: Erreur Conflit d'horaire
            App-->>Ens: Affiche erreur inline dans la boite de dialogue
        else Succes
            Supa-->>App: Seance creee (status = planned)
        end
    end

    Note over Ens,Supa: 2. Appel Temps Reel, Anti-Fraude GPS & Mode Hors-Ligne
    Ens->>App: Ouvre la seance -> Ouvrir l'appel
    App->>Supa: UPDATE sessions SET status = open
    App->>GPS: Recupere position GPS de reference de la salle
    Supa-->>App: Flux Realtime des auto-pointages etudiants
    App->>GPS: Calcule distance Haversine (Anti-Fraude > 200m / GPS absent)
    App-->>Ens: Affiche compteurs + badges GPS verifie ou Anomalie IA

    alt En ligne
        Ens->>App: Tout valider ou pointage P / A / R
        App->>Supa: UPSERT attendances (validation_status = validated)
    else Mode Avion (Hors-ligne)
        Ens->>App: Pointage P / A / R
        App->>SQL: INSERT local_attendances (is_synced = 0)
        App-->>Ens: Bandeau orange pointage(s) hors-ligne
        Note over App,Supa: Au retour d'Internet (SyncService)
        App->>Supa: Synchronisation auto des pointages locaux
        App->>SQL: UPDATE is_synced = 1
    end

    Ens->>App: Cloturer l'appel / Exporter CSV

    Note over Ens,Supa: 3. Traitement d'un justificatif etudiant
    Ens->>App: Ouvre Justificatifs en attente -> Voir piece jointe
    App->>Supa: createSignedUrl(bucket justifications)
    Supa-->>App: Apercu image ou PDF
    Ens->>App: Accepter ou Refuser avec motif
    App->>Supa: UPDATE justifications + INSERT notifications (etudiant)

    Note over Ens,Supa: 4. Justification de sa propre absence sous 24h
    Ens->>App: Ouvre Mes absences (24h) -> Justifier mon absence
    App->>Supa: Upload piece jointe + UPDATE teacher_absences (status = pending)
    App->>Supa: INSERT notifications (Directeur)
```

---

### 3.3. Diagramme de Séquence — Rôle Étudiant

```mermaid
sequenceDiagram
    actor Etu as Etudiant
    participant App as App Flutter
    participant GPS as Geolocator & Mini-IA
    participant Supa as Supabase Auth, DB & Storage

    Note over Etu,Supa: 1. Inscription securisee et attente d'activation Directeur
    Etu->>App: Remplit formulaire Inscription (role = student)
    App->>Supa: auth.signUp() -> Trigger handle_new_user(is_active = false)
    Supa-->>App: Profil cree (desactive par defaut)
    App->>Supa: signOut() immediat
    App-->>Etu: Dialogue Compte en attente d'activation par le directeur

    Note over Etu,Supa: 2. Connexion apres activation & Auto-pointage GPS
    Etu->>App: Se connecter (email, mot de passe)
    App->>Supa: signInWithPassword() + SELECT profiles
    alt Compte non encore active
        App-->>Etu: Acces refuse (compte en attente d'activation)
    else Compte active (is_active = true)
        Supa-->>App: Redirection Espace Etudiant + Emploi du temps
        Etu->>App: Clique Pointer ma presence (seance ouverte)
        App->>GPS: Releve coordonnees GPS (ou null si refuse)
        App->>Supa: INSERT attendances (status = present, auto_declared, lat, lng)
        Supa-->>App: Pointage confirme (diffuse en Realtime a l'enseignant)
    end

    Note over Etu,Supa: 3. Statistiques, Conseil IA, Justificatif & Escalade
    Etu->>App: Ouvre onglet Mes Absences
    App->>Supa: SELECT student_subject_absence_stats
    App->>GPS: MiniAiService.predictPersonalInsight()
    App-->>Etu: Taux par matiere + Carte Conseil IA (score de risque)

    Etu->>App: Clique Justifier l'absence (motif + fichier PDF/Image)
    App->>Supa: Upload fichier -> Storage bucket justifications
    App->>Supa: INSERT justifications (status = pending)
    Supa-->>App: Statut En attente prof

    opt Si l'enseignant refuse le justificatif
        Supa-->>App: Notification de refus + motif enseignant
        Etu->>App: Clique Contester ce refus aupres du directeur
        App->>Supa: UPDATE justifications SET status = escalated
        App->>Supa: INSERT notifications (Directeur)
        App-->>Etu: Statut Arbitrage direction
    end

```
