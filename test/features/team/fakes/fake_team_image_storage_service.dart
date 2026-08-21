import 'dart:typed_data';

import 'package:eventpro/features/team/data/services/team_image_storage_service.dart';

class FakeTeamImageStorageService implements TeamImageStorageService {
  final Map<String, Uint8List> committedBytes = {};
  final List<String> deletedReferences = [];
  final List<String> discardedStaged = [];

  bool failDelete = false;
  bool failCommit = false;

  @override
  Future<String> stageFromPick({
    required Uint8List bytes,
    required String extension,
  }) async => 'team/images/staged/test_1.png';

  @override
  Future<String> commitStaged({
    required String stagedReference,
    required String ownerId,
  }) async {
    if (failCommit) {
      throw Exception('commit failed');
    }
    final reference = 'team/images/${ownerId}_1.png';
    committedBytes[reference] = Uint8List.fromList([1, 2, 3, 4]);
    return reference;
  }

  @override
  Future<void> discardStaged(String? stagedReference) async {
    if (stagedReference != null) {
      discardedStaged.add(stagedReference);
    }
  }

  @override
  Future<void> deleteCommitted(String? imageReference) async {
    if (failDelete) {
      throw Exception('delete failed');
    }
    if (imageReference != null) {
      deletedReferences.add(imageReference);
      committedBytes.remove(imageReference);
    }
  }

  @override
  Future<Uint8List?> readBytes(String imageReference) async {
    return committedBytes[imageReference];
  }

  @override
  Future<bool> exists(String imageReference) async {
    return committedBytes.containsKey(imageReference);
  }
}
