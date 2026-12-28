import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app_language.dart';

class AvatarCropPage extends StatefulWidget {
  const AvatarCropPage({super.key, required this.imagePath});
  final String imagePath;

  @override
  State<AvatarCropPage> createState() => _AvatarCropPageState();
}

class _AvatarCropPageState extends State<AvatarCropPage> {
  final _boundaryKey = GlobalKey();
  ui.Image? _image;
  String? _error;
  double _zoom = 1;
  Offset _offset = Offset.zero;
  double _startZoom = 1;
  Offset _startOffset = Offset.zero;
  Offset _startFocal = Offset.zero;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      _image?.dispose();
      setState(() {
        _image = frame.image;
        _zoom = 1;
        _offset = Offset.zero;
        _error = null;
      });
    } catch (failure) {
      if (mounted) setState(() => _error = '$failure');
    }
  }

  double _sideOf(BuildContext context) =>
      math.min(MediaQuery.sizeOf(context).width - 32, 300.0);

  double _baseScale(double side) =>
      math.max(side / _image!.width, side / _image!.height);

  Offset _clampOffset(Offset value, double side) {
    final scale = _baseScale(side) * _zoom;
    final maxX = math.max(0.0, (_image!.width * scale - side) / 2);
    final maxY = math.max(0.0, (_image!.height * scale - side) / 2);
    return Offset(value.dx.clamp(-maxX, maxX), value.dy.clamp(-maxY, maxY));
  }

  void _setZoom(double value, double side) {
    setState(() {
      _zoom = value.clamp(1.0, 3.0);
      _offset = _clampOffset(_offset, side);
    });
  }

  void _scaleStart(ScaleStartDetails details) {
    _startZoom = _zoom;
    _startOffset = _offset;
    _startFocal = details.focalPoint;
  }

  void _scaleUpdate(ScaleUpdateDetails details, double side) {
    final nextZoom = (_startZoom * details.scale).clamp(1.0, 3.0);
    final nextOffset = _startOffset + (details.focalPoint - _startFocal);
    setState(() {
      _zoom = nextZoom;
      _offset = _clampOffset(nextOffset, side);
    });
  }

  Future<void> _finish() async {
    if (_busy || _image == null) return;
    final side = _sideOf(context);
    setState(() => _busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          _boundaryKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 512 / side);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('PNG 编码失败');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (mounted) Navigator.pop(context, bytes);
    } catch (failure) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr('头像处理失败：{0}', [failure]))));
      }
    }
  }

  Widget _cropView(double side) {
    final image = _image!;
    final scale = _baseScale(side) * _zoom;
    final width = image.width * scale;
    final height = image.height * scale;
    final colors = Theme.of(context).colorScheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        GestureDetector(
          onScaleStart: _scaleStart,
          onScaleUpdate: (details) => _scaleUpdate(details, side),
          child: ClipOval(
            child: RepaintBoundary(
              key: _boundaryKey,
              child: SizedBox(
                width: side,
                height: side,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: (side - width) / 2 + _offset.dx,
                      top: (side - height) / 2 + _offset.dy,
                      width: width,
                      height: height,
                      child: RawImage(image: image, fit: BoxFit.fill),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: Container(
            width: side,
            height: side,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: colors.primary, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('调整头像')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: _busy || image == null ? null : _finish,
              child: Text(_busy ? tr('正在处理…') : tr('完成')),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: image == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          tr('无法读取图片：{0}', [_error]),
                          textAlign: TextAlign.center,
                        ),
                      ),
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final side = _sideOf(context);
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: Text(
                          tr('拖动图片可上下左右移动，滑动调整头像大小'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                      _cropView(side),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const SizedBox(width: 16),
                          Text(tr('头像大小')),
                          Expanded(
                            child: Slider(
                              value: _zoom,
                              min: 1,
                              max: 3,
                              divisions: 40,
                              onChanged: _busy
                                  ? null
                                  : (value) => _setZoom(value, side),
                            ),
                          ),
                          const SizedBox(width: 16),
                        ],
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
