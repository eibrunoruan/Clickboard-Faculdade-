import 'package:clickboard/src/features/dashboard/controllers/notice_controller.dart';
import 'package:clickboard/src/features/dashboard/repository/notice_repository.dart';
import 'package:clickboard/src/features/dashboard/screens/widgets/notice_tile.dart';
import 'package:clickboard/src/models/notice_model.dart';
import 'package:clickboard/src/models/student_model.dart';
import 'package:clickboard/src/providers/supabase_storage_service.dart';
import 'package:clickboard/src/providers/utils_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_storage_service.dart';

const _noticePath = 'CATOLICASC/N/A/Notice/aviso.pdf';

Notice _notice({String? storagePath = _noticePath}) => Notice(
      name: 'Aviso de teste',
      downloadUrl: 'https://exemplo.invalido/aviso.pdf',
      storagePath: storagePath,
    );

Student _student({bool isAdmin = false}) => Student(
      name: 'Usuário de teste',
      roll: 'N/A',
      reg: '',
      email: 'teste@catolicasc.edu.br',
      dept: 'CATOLICASC',
      session: 'N/A',
      isAdmin: isAdmin,
      uid: 'usuario-teste',
    );

class _NoticeRepositoryFake extends NoticeRepository {
  _NoticeRepositoryFake({
    required this.notices,
    required StorageService storageService,
  }) : super(
          storageService: storageService,
          department: 'CATOLICASC',
          session: 'N/A',
        );

  final List<Notice> notices;

  @override
  Future<List<Notice>> getAllNotices() async => notices;
}

ProviderContainer _containerFor({
  required Student user,
  required List<Notice> notices,
  required FakeStorageService storage,
}) {
  final container = ProviderContainer(overrides: [
    noticeRepositoryProvider.overrideWithValue(
      _NoticeRepositoryFake(notices: notices, storageService: storage),
    ),
  ]);
  container.read(myUserProvider.notifier).update(user);
  return container;
}

Widget _noticeList() => Consumer(
      builder: (context, ref, _) {
        final notices = ref.watch(noticeControllerProvider);
        return ListView(
          children: [
            for (var index = 0; index < notices.length; index++)
              NoticeTile(
                col: Colors.transparent,
                notice: notices[index],
              ),
          ],
        );
      },
    );

void main() {
  group('deleteNotice controller', () {
    test('aluno nao autorizado nao chama Storage nem remove o aviso', () async {
      final notice = _notice();
      final storage = FakeStorageService();
      final container = _containerFor(
        user: _student(),
        notices: [notice],
        storage: storage,
      );
      addTearDown(container.dispose);
      final controller = container.read(noticeControllerProvider.notifier);
      await controller.getAllNotices();

      final result = await controller.deleteNotice(notice);

      expect(result.isLeft(), isTrue);
      expect(storage.chamadas, isEmpty);
      expect(container.read(noticeControllerProvider), [notice]);
    });

    test('coordenacao apaga o arquivo e atualiza o estado', () async {
      final notice = _notice();
      final storage = FakeStorageService(
        arquivos: {
          'CATOLICASC/N/A/Notice': [
            const SupabaseStorageObject(
              path: _noticePath,
              name: 'aviso.pdf',
            ),
          ],
        },
      );
      final container = _containerFor(
        user: _student(isAdmin: true),
        notices: [notice],
        storage: storage,
      );
      addTearDown(container.dispose);
      final controller = container.read(noticeControllerProvider.notifier);
      await controller.getAllNotices();

      final result = await controller.deleteNotice(notice);

      expect(result.isRight(), isTrue);
      expect(storage.chamadas, ['delete($_noticePath)']);
      expect(container.read(noticeControllerProvider), isEmpty);
      expect(await storage.list('CATOLICASC/N/A/Notice'), isEmpty);
    });

    test('falha no Storage preserva o aviso no estado', () async {
      final notice = _notice();
      final storage = FakeStorageService()..falhas['delete'] = StateError('Falha');
      final container = _containerFor(
        user: _student(isAdmin: true),
        notices: [notice],
        storage: storage,
      );
      addTearDown(container.dispose);
      final controller = container.read(noticeControllerProvider.notifier);
      await controller.getAllNotices();

      final result = await controller.deleteNotice(notice);

      expect(result.isLeft(), isTrue);
      expect(storage.chamadas, ['delete($_noticePath)']);
      expect(container.read(noticeControllerProvider), [notice]);
    });

    test('aviso externo nao pode ser removido mesmo pela coordenacao',
        () async {
      final notice = _notice(storagePath: null);
      final storage = FakeStorageService();
      final container = _containerFor(
        user: _student(isAdmin: true),
        notices: [notice],
        storage: storage,
      );
      addTearDown(container.dispose);
      final controller = container.read(noticeControllerProvider.notifier);
      await controller.getAllNotices();

      expect(controller.canDeleteNotice(notice), isFalse);
      expect((await controller.deleteNotice(notice)).isLeft(), isTrue);
      expect(storage.chamadas, isEmpty);
      expect(container.read(noticeControllerProvider), [notice]);
    });
  });

  group('NoticeTile exclusao', () {
    testWidgets('exibe lixeira apenas para coordenacao', (tester) async {
      final storage = FakeStorageService();
      final container = _containerFor(
        user: _student(),
        notices: [_notice()],
        storage: storage,
      );
      addTearDown(container.dispose);
      await container.read(noticeControllerProvider.notifier).getAllNotices();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(body: _noticeList()),
          ),
        ),
      );

      expect(find.byTooltip('Retirar aviso'), findsNothing);
      expect(find.byIcon(Icons.download), findsOneWidget);
    });

    testWidgets('cancelar mantem aviso e nao chama Storage', (tester) async {
      final storage = FakeStorageService();
      final container = _containerFor(
        user: _student(isAdmin: true),
        notices: [_notice()],
        storage: storage,
      );
      addTearDown(container.dispose);
      await container.read(noticeControllerProvider.notifier).getAllNotices();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(body: _noticeList()),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Retirar aviso'));
      await tester.pumpAndSettle();
      expect(find.text('Deseja realmente retirar este aviso do ar?'),
          findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(storage.chamadas, isEmpty);
      expect(find.text('Aviso de teste'), findsOneWidget);
      expect(find.text('Deseja realmente retirar este aviso do ar?'),
          findsNothing);
    });

    testWidgets('confirmar remove o card e mostra sucesso', (tester) async {
      final storage = FakeStorageService();
      final container = _containerFor(
        user: _student(isAdmin: true),
        notices: [_notice()],
        storage: storage,
      );
      addTearDown(container.dispose);
      await container.read(noticeControllerProvider.notifier).getAllNotices();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(body: _noticeList()),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Retirar aviso'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();

      expect(storage.chamadas, ['delete($_noticePath)']);
      expect(find.text('Aviso de teste'), findsNothing);
      expect(find.text('Aviso retirado do ar com sucesso'), findsOneWidget);
    });
  });
}
