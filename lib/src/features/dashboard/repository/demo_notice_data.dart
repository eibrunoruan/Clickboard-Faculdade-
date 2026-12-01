import '../../../models/notice_model.dart';
import 'notice_repository.dart';

NoticeRepository createDemoNoticeRepository() {
  final notices = [
    Notice(
      name: 'Aviso de demonstração: calendário acadêmico',
      downloadUrl: 'https://example.invalid/calendario.pdf',
      timeCreated: DateTime(2026, 11, 25),
      storagePath: 'demo/Notice/calendario.pdf',
    ),
    Notice(
      name: 'Aviso de demonstração: teste de exclusão',
      downloadUrl: 'https://example.invalid/teste-de-exclusao.pdf',
      timeCreated: DateTime(2026, 11, 20),
      storagePath: 'demo/Notice/teste-de-exclusao.pdf',
    ),
    Notice(
      name: 'Aviso externo de exemplo (sem lixeira)',
      downloadUrl: 'https://example.invalid/aviso-externo.pdf',
      timeCreated: DateTime(2026, 11, 15),
    ),
  ];

  return NoticeRepository(
    department: 'DEMO',
    session: 'DEMO',
    demoNotices: notices,
  );
}
