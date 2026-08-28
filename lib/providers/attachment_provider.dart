import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../models/attachment.dart';
import '../services/api_client.dart';
import '../services/attachment_service.dart';

/// One instance per (entityType, entityId) — created by AttachmentsSection
/// for the record it's shown on.
class AttachmentProvider extends ChangeNotifier {
  final AttachmentService _service;
  final String entityType;
  final int entityId;

  AttachmentProvider(
    ApiClient client, {
    required this.entityType,
    required this.entityId,
  }) : _service = AttachmentService(client);

  List<Attachment> attachments = [];
  bool isLoading = false;
  bool isUploading = false;
  String? errorMessage;

  /// Id of the attachment currently being downloaded/opened, for a
  /// per-row spinner. Null when nothing is in flight.
  int? openingId;

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      attachments = await _service.list(entityType: entityType, entityId: entityId);
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Opens the picker, validates locally, uploads. Returns a message to
  /// show the user (success summary or the reason nothing happened), or
  /// null if the picker was dismissed.
  Future<String?> pickAndUpload() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: kAllowedAttachmentExtensions,
    );
    if (result.isEmpty) return null;

    final tooBig = <String>[];
    final ok = <PlatformFile>[];
    for (final f in result) {
      final size = await f.length();
      if (size > kMaxAttachmentBytes) {
        tooBig.add(f.name);
      } else {
        ok.add(f);
      }
    }

    if (ok.isEmpty) {
      return 'File too large (max 10 MB): ${tooBig.join(', ')}';
    }

    isUploading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final res = await _service.upload(
        entityType: entityType,
        entityId: entityId,
        picked: ok,
      );
      await load();

      final parts = <String>[];
      if (res.message.isNotEmpty) parts.add(res.message);
      if (tooBig.isNotEmpty) parts.add('Skipped (over 10 MB): ${tooBig.join(', ')}');
      return parts.isEmpty ? 'Upload complete.' : parts.join(' ');
    } catch (e) {
      return e.toString();
    } finally {
      isUploading = false;
      notifyListeners();
    }
  }

  /// Downloads to a temp file and hands it back for the UI to open.
  /// Returns null (and sets errorMessage) on failure.
  Future<File?> download(Attachment attachment) async {
    openingId = attachment.id;
    errorMessage = null;
    notifyListeners();
    try {
      return await _service.downloadToTemp(attachment);
    } catch (e) {
      errorMessage = e.toString();
      return null;
    } finally {
      openingId = null;
      notifyListeners();
    }
  }

  Future<String?> deleteAttachment(int id, {bool deleteBackup = false}) async {
    try {
      await _service.delete(id, deleteBackup: deleteBackup);
      attachments.removeWhere((a) => a.id == id);
      notifyListeners();
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}
