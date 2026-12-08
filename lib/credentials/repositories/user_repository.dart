import 'package:planeje/credentials/entities/user.dart';

abstract class UserRepository {
  Future<void> register(String email, String password);
  Future<User?> findByEmail(String email);
  Future<String> update(String token);

  Future<int?> tableUserContainsRegister();
}
