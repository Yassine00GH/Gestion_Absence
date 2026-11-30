import 'package:flutter/foundation.dart';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';

/// ChangeNotifier provider managing authentication state and role-based session.
class AuthProvider extends ChangeNotifier {
  final AuthRepository authRepository;

  Profile? _currentProfile;
  bool _isLoading = false;
  String? _errorMessage;
  String? _pendingActivationMessage;

  AuthProvider({required this.authRepository});

  Profile? get currentProfile => _currentProfile;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get pendingActivationMessage => _pendingActivationMessage;
  bool get isAuthenticated =>
      _currentProfile != null && _currentProfile!.isActive;

  void clearError() {
    if (_errorMessage != null || _pendingActivationMessage != null) {
      _errorMessage = null;
      _pendingActivationMessage = null;
      notifyListeners();
    }
  }

  Future<void> checkAuthStatus() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentProfile = await authRepository.getCurrentProfile();
    } on Failure catch (e) {
      _currentProfile = null;
      _errorMessage = e.message;
    } catch (_) {
      _currentProfile = null;
      _errorMessage = 'Impossible de vérifier la session.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentProfile = await authRepository.signIn(
        email: email,
        password: password,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _currentProfile = null;
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _currentProfile = null;
      _errorMessage = 'Erreur lors de la connexion. Veuillez réessayer.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _pendingActivationMessage = null;
    notifyListeners();

    try {
      final createdProfile = await authRepository.signUp(
        email: email,
        password: password,
        fullName: fullName,
        role: role,
      );
      if (createdProfile.isActive) {
        _currentProfile = createdProfile;
      } else {
        _currentProfile = null;
        _pendingActivationMessage =
            'Votre compte a été créé et reste désactivé jusqu\'à son activation par le directeur.';
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _currentProfile = null;
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _currentProfile = null;
      _errorMessage = 'Erreur lors de l\'inscription. Veuillez réessayer.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await authRepository.signOut();
    } catch (_) {}
    _currentProfile = null;
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }
}

