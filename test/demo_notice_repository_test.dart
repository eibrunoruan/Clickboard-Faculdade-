import 'package:clickboard/src/features/dashboard/repository/notice_repository.dart';
import 'package:clickboard/src/models/notice_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('avisos de demonstração são listados e excluídos sem acessar o Storage',
      () async {
    final notice = Notice(
      name: 'Aviso fictício',
      downloadUrl: 'https://example.invalid/aviso.pdf',
      storagePath: 'demo/Notice/aviso.pdf',
    );
    final repository = NoticeRepository(
      department: 'DEMO',
      session: 'DEMO',
      demoNotices: [notice],
    );

    expect(await repository.getAllNotices(), [notice]);

    await repository.deleteNotice(notice);

    expect(await repository.getAllNotices(), isEmpty);
  });
}
