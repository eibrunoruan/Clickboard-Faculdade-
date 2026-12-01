import 'dart:io';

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

@riverpod
Future<void> noticeFuture(NoticeFutureRef ref, {bool isRefreshed = false}) {
  return ref
      .watch(noticeControllerProvider.notifier)
      .getAllNotices(isRefreshed: isRefreshed);
}

@Riverpod(keepAlive: true)
class NoticeController extends _$NoticeController {
  NoticeRepository get _noticeRepository =>
      ref.read(noticeRepositoryProvider);

  @override
  List<Notice> build() {
    return [];
  }

  Future<void> getAllNotices({bool isRefreshed = false}) async {
    if (!isRefreshed && state.isNotEmpty) return;
    state = await _noticeRepository.getAllNotices();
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
    if (notice.storagePath == null || notice.storagePath!.isEmpty) {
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
    // Path : /data/user/0/com.example.jgec_notice/cache/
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
