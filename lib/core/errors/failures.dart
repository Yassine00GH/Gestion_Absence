/// Base class for domain and data layer failures with user-friendly messages in French.
abstract class Failure {
  final String message;

  const Failure(this.message);

  @override
  String toString() => message;
}

class ServerFailure extends Failure {
  const ServerFailure([
    super.message = 'Une erreur serveur est survenue. Veuillez réessayer.',
  ]);
}

class AuthFailure extends Failure {
  const AuthFailure([
    super.message = 'Erreur d\'authentification. Vérifiez vos identifiants.',
  ]);
}

class CacheFailure extends Failure {
  const CacheFailure([
    super.message = 'Erreur lors de l\'accès au stockage local hors-ligne.',
  ]);
}

class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'Aucune connexion réseau disponible.',
  ]);
}

