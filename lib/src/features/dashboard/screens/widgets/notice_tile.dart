import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';

import '../../../../core/utils/utils.dart';
import '../../../../models/notice_model.dart';
import '../../../../providers/utils_providers.dart';
import '../../controllers/notice_controller.dart';

class NoticeTile extends ConsumerStatefulWidget {
  const NoticeTile({
    super.key,
    required this.col,
    required this.notice,
  });

  final Color col;
  final Notice notice;

  @override
  ConsumerState<NoticeTile> createState() => _NoticeTileState();
}

class _NoticeTileState extends ConsumerState<NoticeTile> {
  bool _isDeleting = false;

  openNotice() async {
    var file = await ref
        .read(noticeControllerProvider.notifier)
        .saveNoticeFile(widget.notice);
    file.fold(
        (l) => showSnackBar(
            context: context, title: l, snackBarType: SnackBarType.error),
        (r) async => await OpenFile.open(r));
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Retirar aviso'),
        content: const Text('Deseja realmente retirar este aviso do ar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final scaffoldMessenger = ScaffoldMessenger.of(context);
    setState(() => _isDeleting = true);
    final result = await ref
        .read(noticeControllerProvider.notifier)
        .deleteNotice(widget.notice);
    if (mounted) setState(() => _isDeleting = false);
    result.fold(
      (message) => scaffoldMessenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(message, style: const TextStyle(fontSize: 15)),
          backgroundColor: SnackBarType.error.backgroundColor,
        )),
      (_) => scaffoldMessenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text(
            'Aviso retirado do ar com sucesso',
            style: TextStyle(fontSize: 15),
          ),
          backgroundColor: Colors.green,
        )),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(myUserProvider);
    final canDelete = ref
        .read(noticeControllerProvider.notifier)
        .canDeleteNotice(widget.notice);

    return ListTile(
      tileColor: widget.col,
      title: Text(widget.notice.name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canDelete)
            IconButton(
              tooltip: 'Retirar aviso',
              icon: const Icon(Icons.delete, color: Colors.grey),
              onPressed: _isDeleting ? null : _confirmDelete,
            ),
          IconButton(
            icon: const Icon(
              Icons.download,
              color: Colors.grey,
            ),
            onPressed: () async {
              var path = await ref
                  .read(noticeControllerProvider.notifier)
                  .downloadNotice(widget.notice);
              path.fold(
                  (l) => showSnackBar(
                      context: context,
                      title: l,
                      snackBarType: SnackBarType.error), (r) {
                showSnackBar(
                    context: context,
                    title: 'File saved in $r',
                    snackBarType: SnackBarType.good);
              });
            },
          ),
        ],
      ),
      subtitle: Text(
          DateFormat.yMMMd()
              .format(widget.notice.timeCreated ?? DateTime.now()),
          style: Theme.of(context)
              .textTheme
              .bodyLarge!
              .copyWith(color: Colors.grey[700])),
      onTap: openNotice,
    );
  }
}
