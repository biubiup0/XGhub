import 'package:flutter/material.dart';

import '../../app_language.dart';
import '../widgets/search_field.dart';

Future<String?> showVideoSearchSheet(
  BuildContext context, {
  String initialQuery = '',
}) => showModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
  builder: (context) => _VideoSearchSheet(initialQuery: initialQuery),
);

class _VideoSearchSheet extends StatefulWidget {
  const _VideoSearchSheet({required this.initialQuery});
  final String initialQuery;

  @override
  State<_VideoSearchSheet> createState() => _VideoSearchSheetState();
}

class _VideoSearchSheetState extends State<_VideoSearchSheet> {
  late final TextEditingController _controller;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
    if (widget.initialQuery.isNotEmpty) {
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.initialQuery.length,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text.trim());

  void _reset() => Navigator.of(context).pop('');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(tr('搜索视频'), style: theme.textTheme.titleMedium),
              const Spacer(),
              if (widget.initialQuery.isNotEmpty)
                TextButton(onPressed: _reset, child: Text(tr('返回推荐'))),
            ],
          ),
          const SizedBox(height: 8),
          SearchField(
            hint: tr('输入片名或关键词'),
            controller: _controller,
            focusNode: _focus,
            autofocus: true,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _submit, child: Text(tr('搜索并播放'))),
        ],
      ),
    );
  }
}
