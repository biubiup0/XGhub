import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_language.dart';
import '../theme/motion.dart';
import '../widgets/focus_ring.dart';
import '../widgets/form_text_field.dart';
import '../widgets/motion/motion_widgets.dart';

Future<bool> showPasswordDialog(
  BuildContext context, {
  required String title,
  String? helper,
  required Future<void> Function(String pin) onSubmit,
  Future<void> Function()? onBiometric,
  String? biometricLabel,
  IconData? biometricIcon,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordDialog(
        title: title,
        helper: helper,
        onSubmit: onSubmit,
        onBiometric: onBiometric,
        biometricLabel: biometricLabel,
        biometricIcon: biometricIcon,
      ),
    ) ??
    false;

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({
    required this.title,
    required this.helper,
    required this.onSubmit,
    this.onBiometric,
    this.biometricLabel,
    this.biometricIcon,
  });
  final String title;
  final String? helper;
  final Future<void> Function(String pin) onSubmit;
  final Future<void> Function()? onBiometric;
  final String? biometricLabel;
  final IconData? biometricIcon;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog>
    with SingleTickerProviderStateMixin {
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  final _pin = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _shake.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_pin.text);
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failure is StateError ? failure.message : '$failure';
        });
        if (!Motion.reduced(context)) _shake.forward(from: 0);
      }
    }
  }

  Future<void> _submitBiometric() async {
    if (_busy || widget.onBiometric == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onBiometric!();
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failure is StateError ? failure.message : '$failure';
        });
        if (!Motion.reduced(context)) _shake.forward(from: 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 352,
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            math.sin(_shake.value * math.pi * 4) * 8 * (1 - _shake.value),
            0,
          ),
          child: child,
        ),
        child: FormTextField(
          controller: _pin,
          autofocus: true,
          obscure: true,
          enabled: !_busy,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: tr('密码'),
            helperText: widget.helper,
            errorText: _error,
            contentPadding: const EdgeInsets.fromLTRB(14, 20, 14, 18),
          ),
        ),
      ),
    ),
    actions: [
      if (widget.onBiometric != null)
        FocusRing(
          radius: 20,
          child: TextButton.icon(
            onPressed: _busy ? null : _submitBiometric,
            icon: Icon(
              widget.biometricIcon ?? Icons.fingerprint_rounded,
              size: 18,
            ),
            label: Text(widget.biometricLabel ?? tr('人脸/指纹验证')),
          ),
        ),
      FocusRing(
        radius: 20,
        child: TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('取消')),
        ),
      ),
      FocusRing(
        radius: 20,
        child: FilledButton(
          onPressed: _busy ? null : _submit,
          child: FadeSwitcher(
            duration: Motion.short,
            child: Text(_busy ? tr('正在验证…') : tr('登录'), key: ValueKey(_busy)),
          ),
        ),
      ),
    ],
  );
}
