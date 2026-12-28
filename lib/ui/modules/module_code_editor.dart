import 'package:flutter/material.dart';

import '../../app_language.dart';
import '../../local_store.dart';
import '../../source_modules.dart';
import '../app_scope.dart';

class ModuleCodeEditorPage extends StatefulWidget {
  const ModuleCodeEditorPage({
    super.key,
    required this.store,
    required this.module,
  });
  final LocalStore store;
  final SourceModule module;

  @override
  State<ModuleCodeEditorPage> createState() => _ModuleCodeEditorPageState();
}

class _ModuleCodeEditorPageState extends State<ModuleCodeEditorPage> {
  final _code = TextEditingController();
  var _loaded = false;
  var _loading = true;
  var _saving = false;
  var _dirty = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _read();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final code = await AppScope.of(
        context,
      ).repository.moduleSource(widget.module.id);
      if (!mounted) return;
      _code.text = code;
      setState(() {
        _loading = false;
        _dirty = false;
      });
    } catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = tr('无法读取代码：{0}', [failure]);
      });
    }
  }

  Future<void> _save() async {
    if (_saving || _loading || !_dirty) return;
    setState(() => _saving = true);
    try {
      await AppScope.of(
        context,
      ).repository.saveModuleSource(widget.module.id, _code.text);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('代码已保存并重新加载'))));
    } catch (failure) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('保存失败：{0}', [failure]))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(tr('代码编辑')),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton(
            onPressed: _saving || _loading || !_dirty ? null : _save,
            child: Text(_saving ? tr('正在保存…') : tr('保存')),
          ),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              tr('直接编辑模块的 main.js。保存时会检查语法并立即重新加载模块。'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    ),
  );

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error case final error?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(error, textAlign: TextAlign.center),
              FilledButton(onPressed: _read, child: Text(tr('重试'))),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: TextField(
        controller: _code,
        enabled: !_saving,
        expands: true,
        minLines: null,
        maxLines: null,
        textAlignVertical: TextAlignVertical.top,
        keyboardType: TextInputType.multiline,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 13,
          height: 1.45,
        ),
        decoration: InputDecoration(
          hintText: 'main.js',
          contentPadding: const EdgeInsets.all(12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onChanged: (_) {
          if (!_dirty) setState(() => _dirty = true);
        },
      ),
    );
  }
}
