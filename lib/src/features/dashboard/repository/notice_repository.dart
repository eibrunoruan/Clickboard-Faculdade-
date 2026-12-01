import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:html/parser.dart';
import 'package:http/http.dart';
import 'package:intl/intl.dart';

import '../../../models/notice_model.dart';
import '../../../providers/supabase_storage_service.dart';
import '../../../providers/utils_providers.dart';

/// Observes the profile because its department and session determine the
/// notices folder.
final noticeRepositoryProvider = Provider<NoticeRepository>((ref) {
  final user = ref.watch(myUserProvider);
  return NoticeRepository(
    department: user?.dept ?? '',
    session: user?.session ?? '',
  );
});

class NoticeRepository {
  final StorageService? _storageService;
  final List<Notice>? _demoNotices;
  final Client _httpClient;
  final String _noticesFolder;
  final String department, session;

  NoticeRepository({
    StorageService? storageService,
    Client? httpClient,
    required this.department,
    required this.session,
    List<Notice>? demoNotices,
  })  : _storageService = storageService,
        _demoNotices = demoNotices,
        _httpClient = httpClient ?? Client(),
        _noticesFolder = '$department/$session/Notice';

  StorageService get _storage => _storageService ?? SupabaseStorageService();

  Future<List<Notice>> getAllNotices() async {
    final demoNotices = _demoNotices;
    if (demoNotices != null) return List.of(demoNotices);

    List<Notice> notices = [];
    notices.addAll(await getFBNotices());
    notices.addAll(await getCollegeNotices());
    notices = notices
        .sortWithDate((instance) => instance.timeCreated ?? DateTime.now())
        .reversed
        .toList();
    return notices;
  }

  /// A storage failure is allowed to reach the screen instead of appearing as
  /// an empty notice board.
  Future<List<Notice>> getFBNotices() async {
    List<Notice> fbNotices = [];
    final files = await _storage.list(_noticesFolder);
    for (var file in files) {
      fbNotices.add(Notice(
        name: file.name.split('.pdf')[0],
        downloadUrl: await _storage.signedUrl(file.path),
        timeCreated: file.timeCreated,
        storagePath: file.path,
      ));
    }
    return fbNotices;
  }

  Future<void> deleteNotice(Notice notice) async {
    final demoNotices = _demoNotices;
    if (demoNotices != null) {
      if (!demoNotices.remove(notice)) {
        throw StateError('Aviso de demonstração não encontrado');
      }
      return;
    }

    final path = notice.storagePath;
    if (path == null || path.isEmpty) {
      throw ArgumentError('Este aviso não possui arquivo no Storage');
    }
    await _storage.delete(path);
  }

  Future<List<Notice>> getCollegeNotices() async {
    List<Notice> webNotices = [];
    final url = Uri.parse('https://jgec.ac.in/announcement/1');
    try {
      final Response response = await _httpClient.get(url);
      var document = parse(response.body);
      webNotices = document.querySelectorAll('div.notice-info').map((e) {
        return Notice(
            name: e.querySelector('a')?.innerHtml.trim() ?? '',
            downloadUrl: e.querySelector('a')?.attributes['href']?.trim() ?? '',
            timeCreated: DateFormat('dd MMMM yyyy')
                .parse(e.querySelector('span')!.innerHtml.trim()));
      }).toList();
    } catch (e) {
      debugPrint('Avisos do site da faculdade indisponiveis: $e');
    }
    return webNotices;
  }

  /// Publishes a notice and returns the signed URL and storage path for display.
  Future<Notice> publishNotice({
    required String title,
    String? content,
    PlatformFile? file,
    Uint8List? fileBytes,
    Uint8List? pdf,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('O título do aviso não pode ser vazio');
    }

    final fileName = cleanTitle.toLowerCase().endsWith('.pdf')
        ? cleanTitle
        : '$cleanTitle.pdf';
    final bytes = pdf ??
        fileBytes ??
        (file != null
            ? await file.readAsBytes()
            : Uint8List.fromList(utf8.encode(
                (content != null && content.trim().isNotEmpty)
                    ? content.trim()
                    : cleanTitle,
              )));
    final downloadUrl = await _storage.uploadBytes(
      folder: _noticesFolder,
      fileName: fileName,
      bytes: bytes,
      contentType: 'application/pdf',
    );
    return Notice(
      name: cleanTitle,
      downloadUrl: downloadUrl,
      timeCreated: DateTime.now(),
      storagePath: '$_noticesFolder/$fileName',
    );
  }
}
