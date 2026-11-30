import 'dart:async';

import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/data/models/profile_model.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Remote data source contract for Supabase Authentication and `profiles` table.
abstract class AuthRemoteDataSource {
  Future<ProfileModel?> getCurrentProfile();
  Future<ProfileModel> signIn({
    required String email,
    required String password,
  });
  Future<ProfileModel> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
  });
  Future<void> signOut();
}

/// Implementation of [AuthRemoteDataSource] using `supabase_flutter` v2.
class SupabaseAuthRemoteDataSource implements AuthRemoteDataSource {
  final SupabaseClient client;

  const SupabaseAuthRemoteDataSource({required this.client});

  @override
  Future<ProfileModel?> getCurrentProfile() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) {
        return null;
      }

      final data = await client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 6));

      if (data == null) {
        return null;
      }

      final profile = ProfileModel.fromJson(data);
      if (!profile.isActive) {
        await client.auth.signOut(scope: SignOutScope.local);
        throw const AuthFailure(
          'Votre compte est en attente d\'activation par le directeur ou a été désactivé.',
        );
      }

      return profile;
    } on AuthFailure {
      rethrow;
    } on TimeoutException {
      return null;
    } on PostgrestException catch (e) {
      throw ServerFailure(
        'Erreur lors de la récupération du profil : ${e.message}',
      );
    } on AuthException catch (e) {
      throw AuthFailure(_translateAuthError(e.message));
    } catch (_) {
      throw const ServerFailure(
        'Impossible de récupérer votre session. Vérifiez votre connexion.',
      );
    }
  }

  @override
  Future<ProfileModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Identifiants invalides.');
      }

      final data = await client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .single();

      final profile = ProfileModel.fromJson(data);
      if (!profile.isActive) {
        await client.auth.signOut(scope: SignOutScope.local);
        throw const AuthFailure(
          'Votre compte n\'est pas encore activé par le directeur (ou a été désactivé).',
        );
      }

      return profile;
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_translateAuthError(e.message));
    } on PostgrestException catch (e) {
      throw ServerFailure(
        'Profil utilisateur introuvable dans la base (${e.message}).',
      );
    } catch (_) {
      throw const ServerFailure(
        'Une erreur inattendue est survenue lors de la connexion.',
      );
    }
  }

  @override
  Future<ProfileModel> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
  }) async {
    if (role == UserRole.director) {
      throw const AuthFailure(
        'Le rôle Directeur ne peut pas être choisi à l\'inscription.',
      );
    }

    try {
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'role': role.value,
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Impossible de créer le compte.');
      }

      final data = await client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      final profile = data != null
          ? ProfileModel.fromJson(data)
          : ProfileModel(
              id: user.id,
              email: email.trim(),
              fullName: fullName.trim(),
              role: role,
              isActive: false,
            );

      // Tout nouveau compte étudiant/enseignant reste désactivé jusqu'à activation par le directeur.
      if (!profile.isActive) {
        await client.auth.signOut(scope: SignOutScope.local);
      }

      return profile;
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_translateAuthError(e.message));
    } on PostgrestException catch (e) {
      throw ServerFailure(
        'Erreur base de données lors de l\'inscription : ${e.message}',
      );
    } catch (_) {
      throw const ServerFailure(
        'Une erreur inattendue est survenue lors de l\'inscription.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Local sign out should be silent and never block the user
    }
  }

  String _translateAuthError(String rawMessage) {
    final lower = rawMessage.toLowerCase();
    if (lower.contains('failed host lookup') ||
        lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('no address associated') ||
        lower.contains('network')) {
      return 'Connexion impossible au serveur. Vérifiez l\'accès Internet ou le réseau de votre émulateur.';
    }
    if (lower.contains('invalid login credentials')) {
      return 'Email ou mot de passe incorrect.';
    }
    if (lower.contains('user already registered')) {
      return 'Un compte existe déjà avec cette adresse email.';
    }
    if (lower.contains('password should be at least')) {
      return 'Le mot de passe doit contenir au moins 6 caractères.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Veuillez confirmer votre adresse email avant de vous connecter.';
    }
    return rawMessage;
  }
}

