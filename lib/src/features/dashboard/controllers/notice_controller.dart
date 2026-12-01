import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:http/http.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/utils/utils.dart';
import '../../../models/notice_model.dart';
import '../../../providers/type_defs.dart';
import '../../../providers/utils_providers.dart';
import '../repository/notice_repository.dart';

part 'notice_controller.g.dart';

enum NoticePublishStatus { initial, loading, success, error }

class NoticePublishState {
  final NoticePublishStatus status;
  final String? errorMessage;
  final String? successMessage;

  const NoticePublishState({
    this.status = NoticePublishStatus.initial,
    this.errorMessage,
    this.successMessage,
  });

  const NoticePublishState.initial() : this(status: NoticePublishStatus.initial);
  const NoticePublishState.loading() : this(status: NoticePublishStatus.loading);
  const NoticePublishState.success([String message = 'Aviso publicado com sucesso!'])
      : this(status: NoticePublishStatus.success, successMessage: message);
  const NoticePublishState.error(String message)
      : this(status: NoticePublishStatus.error, errorMessage: message);

  bool get isLoading => status == NoticePublishStatus.loading;
  bool get isSuccess => status == NoticePublishStatus.success;
  bool get isError => status == NoticePublishStatus.error;
}

class NoticePublishStateNotifier extends StateNotifier<NoticePublishState> {
  NoticePublishStateNotifier() : super(const NoticePublishState.initial());

  void setInitial() => state = const NoticePublishState.initial();
  void setLoading() => state = const NoticePublishState.loading();
  void setSuccess([String message = 'Aviso publicado com sucesso!']) =>
      state = NoticePublishState.success(message);
  void setError(String message) => state = NoticePublishState.error(message);
}

final noticePublishStateProvider =
    StateNotifierProvider<NoticePublishStateNotifier, NoticePublishState>((ref) {
  return NoticePublishStateNotifier();
});

@riverpod
Future<void> noticeFuture(NoticeFutureRef ref, {bool isRefreshed = false}) {
  return ref
      .watch(noticeControllerProvider.notifier)
      .getAllNotices(isRefreshed: isRefreshed);
}

@Riverpod(keepAlive: true)
class NoticeController extends _$NoticeController {
  NoticeRepository? _customRepository;

  NoticeRepository get _noticeRepository =>
      _customRepository ?? ref.read(noticeRepositoryProvider);

  @visibleForTesting
  set repository(NoticeRepository repo) => _customRepository = repo;

  void init() {}

  @override
  List<Notice> build() {
    return [];
  }

  Future<void> getAllNotices({bool isRefreshed = false}) async {
    if (!isRefreshed && state.isNotEmpty) return;
    state = await _noticeRepository.getAllNotices();
  }

  /// Places a newly published notice at the top without reloading the board.
  void addPublished(Notice notice) {
    state = [notice, ...state.where((n) => n.name != notice.name)];
  }

  /// Publishes an academic notice and updates the legacy publication state.
  FutureEither<void> publishNotice({
    required String title,
    String? content,
    PlatformFile? file,
    Uint8List? fileBytes,
  }) async {
    final publishNotifier = ref.read(noticePublishStateProvider.notifier);
    publishNotifier.setLoading();

    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      const msg = 'Informe o título do aviso';
      publishNotifier.setError(msg);
      return left(msg);
    }

    try {
      final notice = await _noticeRepository.publishNotice(
        title: cleanTitle,
        content: content,
        file: file,
        fileBytes: fileBytes,
      );
      addPublished(notice);

      const successMsg = 'Aviso publicado com sucesso!';
      publishNotifier.setSuccess(successMsg);
      return right(null);
    } catch (_) {
      const errorMsg =
          'Erro de conexão ao enviar aviso. Verifique sua rede e tente novamente';
      publishNotifier.setError(errorMsg);
      return left(errorMsg);
    }
  }

  bool canDeleteNotice(Notice notice) {
    final storagePath = notice.storagePath;
    return (ref.read(myUserProvider)?.isAdmin ?? false) &&
        storagePath != null &&
        storagePath.isNotEmpty;
  }

  FutureVoid deleteNotice(Notice notice) async {
    if (!(ref.read(myUserProvider)?.isAdmin ?? false)) {
      return left('Você não tem permissão para retirar este aviso do ar');
    }

    final storagePath = notice.storagePath;
    if (storagePath == null || storagePath.isEmpty) {
      return left('Este aviso não pode ser removido pelo aplicativo');
    }

    try {
      await _noticeRepository.deleteNotice(notice);
      state = state.where((item) => item != notice).toList();
      return right(null);
    } catch (e) {
      return left('Não foi possível retirar o aviso do ar: $e');
    }
  }

  FutureEither<String> saveNoticeFile(Notice notice) async {
    String appTempDir = (await getTemporaryDirectory()).path;
    String name = '${notice.name}.pdf';
    String filePath = '$appTempDir/$name';
    final file = File(filePath);
    try {
      Response resp = await get(Uri.parse(notice.downloadUrl));
      await file.writeAsBytes(resp.bodyBytes);
    } catch (e) {
      return left(e.toString());
    }
    return right(filePath);
  }

  FutureEither<String> downloadNotice(Notice doc) async {
    String filePath = (await getDownloadPath())!;
    String name = '${doc.name}.pdf';
    final file = File('$filePath/$name');
    try {
      if (await Permission.manageExternalStorage.request().isGranted) {
        Response resp = await get(Uri.parse(doc.downloadUrl));
        await file.writeAsBytes(resp.bodyBytes);
        return right(filePath);
      }
    } catch (e) {
      return left(e.toString());
    }
    return left('Permita o acesso aos arquivos para baixar o aviso');
  }
}
