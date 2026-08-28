import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../config/api_config.dart';
import '../models/attachment.dart';
import 'api_client.dart';

/// File types the web CRM accepts — enforced client-side too so an
/// obviously-wrong pick is rejected before the upload round-trip.
const kAllowedAttachmentExtensions = [
  'jpg', 'jpeg', 'png', 'gif', 'pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt',
];

const kMaxAttachmentBytes = 10 * 1024 * 1024; // 10 MB, matches `max:10240` KB

class AttachmentService {
  final ApiClient _client;

  AttachmentService(this._client);

  /// GET /api/attachments?entity_type=..&entity_id=..
  Future<List<Attachment>> list({
    required String entityType,
    required int entityId,
  }) async {
    final response = await _client
        .get('${ApiConfig.attachments}?entity_type=$entityType&entity_id=$entityId');
    final data = response['data'] as List<dynamic>? ?? const [];
    return data.map((j) => Attachment.fromJson(Map<String, dynamic>.from(j))).toList();
  }

  /// POST /api/attachments (multipart) — the server writes each file to
  /// both the VPS disk and Google Drive and reports what landed where.
  Future<AttachmentUploadResult> upload({
    required String entityType,
    required int entityId,
    required List<PlatformFile> picked,
  }) async {
    final files = <http.MultipartFile>[];
    for (final f in picked) {
      final path = f.path;
      if (path == null) continue;
      files.add(await http.MultipartFile.fromPath('file[]', path, filename: f.name));
    }

    if (files.isEmpty) {
      return AttachmentUploadResult(
        created: const [], rejected: const [], partial: const [], failed: const [],
        message: 'No readable files were selected.',
      );
    }

    final response = await _client.postMultipart(
      ApiConfig.attachments,
      fields: {'Entity_Type': entityType, 'Entity_ID': '$entityId'},
      files: files,
    );
    return AttachmentUploadResult.fromJson(Map<String, dynamic>.from(response));
  }

  /// GET /api/attachments/{id}/download — pulls the bytes with the bearer
  /// token and drops them in the temp dir so the OS can open the file.
  Future<File> downloadToTemp(Attachment attachment) async {
    final response =
        await _client.getRaw('${ApiConfig.attachments}/${attachment.id}/download');

    final dir = await getTemporaryDirectory();
    // Namespace by id so two attachments with the same original name don't
    // clobber each other in the temp dir.
    final safeName = attachment.originalName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    final file = File('${dir.path}/attach_${attachment.id}_$safeName');
    await file.writeAsBytes(response.bodyBytes, flush: true);
    return file;
  }

  /// DELETE /api/attachments/{id}?delete_backup=0|1
  Future<void> delete(int id, {bool deleteBackup = false}) async {
    await _client.delete('${ApiConfig.attachments}/$id?delete_backup=${deleteBackup ? 1 : 0}');
  }
}
