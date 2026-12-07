import '../../domain/models/user_profile.dart';
import '../../domain/repositories/i_profile_repository.dart';
import '../datasources/local/database.dart';

class ProfileRepositoryImpl implements IProfileRepository {
  final AppDatabase _db;
  AppDatabase get database => _db;

  ProfileRepositoryImpl({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  @override
  Stream<List<UserProfile>> watchProfiles() => _db.watchProfiles();

  @override
  Stream<UserProfile?> watchActiveProfile() => _db.watchActiveProfile();

  @override
  Future<void> switchProfile(String userId) async {
    await _db.switchActiveProfile(userId);
  }

  @override
  Future<void> deleteProfile(String userId) => _db.deleteProfile(userId);

  @override
  Future<void> createProfile(UserProfile profile) async {
    await _db.upsertProfile(profile);
  }

  @override
  Future<void> updateProfile(UserProfile profile) async {
    await _db.upsertProfile(profile);
  }
}
