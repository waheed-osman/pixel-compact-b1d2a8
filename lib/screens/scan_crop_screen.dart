import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/scan_page.dart';
import '../providers/app_provider.dart';
import '../services/scanner_service.dart';

enum _CropMode { perspective, rect }

/// شاشة القص: بتظهر أول ما تصوّر أو تختار صورة، وبعدين من زرار "ضبط الحواف".
/// وضعين:
///  - حواف المستند: 4 دوائر حرة بتصحح المنظور (للورقة المصورة بزاوية)
///  - قص مستطيل: إطار بحواف قابلة للسحب + ضبط الميل + لف + نسب جاهزة
/// بترجع true لو المستخدم ضغط ✓، وإلا false.
class ScanCropScreen extends StatefulWidget {
  final String pageId;

  const ScanCropScreen({super.key, required this.pageId});

  @override
  State<ScanCropScreen> createState() => _ScanCropScreenState();
}

class _ScanCropScreenState extends State<ScanCropScreen> {
  static const List<String> _aspectLabels = ['مخصص', 'ثابت', '1:1', '2:3', '3:2', 'A4'];

  ScanPage? _page;
  _CropMode _mode = _CropMode.perspective;

  // وضع المنظور: أركان بنسب من 0 إلى 1 على الصورة الأصلية
  List<double> _quad = [];
  List<double> _initialQuad = [];

  // وضع المستطيل (كل القيم بوحدة بيكسل الصورة)
  Rect _rect = Rect.zero;
  int _turns = 0;
  double _angle = 0;
  int _aspectIdx = 0;
  double? _ratio;

  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    for (final p in provider.scanPages) {
      if (p.id == widget.pageId) {
        _page = p;
        break;
      }
    }
    final page = _page;
    if (page != null) {
      _quad = List<double>.from(page.corners);
      _initialQuad = List<double>.from(page.corners);
    }
  }

  double get _sw => _page!.sourceWidth.toDouble();
  double get _sh => _page!.sourceHeight.toDouble();
  double get _cw => _turns.isOdd ? _sh : _sw;
  double get _ch => _turns.isOdd ? _sw : _sh;

  // ---------------- هندسة وضع المستطيل ----------------

  /// نقطة في لوحة العرض (بيكسل) -> نقطة على الصورة الأصلية (نسبة 0..1)
  Offset _toSourceNorm(Offset p) {
    final theta = (_turns * 90 + _angle) * math.pi / 180;
    final vx = p.dx - _cw / 2;
    final vy = p.dy - _ch / 2;
    final c = math.cos(theta);
    final s = math.sin(theta);
    final ux = vx * c + vy * s;
    final uy = -vx * s + vy * c;
    return Offset((_sw / 2 + ux) / _sw, (_sh / 2 + uy) / _sh);
  }

  bool _isValid(Rect r) {
    final pts = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft];
    for (final p in pts) {
      final n = _toSourceNorm(p);
      if (n.dx < -0.0005 || n.dx > 1.0005 || n.dy < -0.0005 || n.dy > 1.0005) {
        return false;
      }
    }
    return true;
  }

  /// لو الإطار خرج بره الصورة (بعد الميل مثلاً) بنصغّره ناحية المنتصف
  void _ensureValid() {
    int guard = 0;
    final cx = _cw / 2;
    final cy = _ch / 2;
    while (!_isValid(_rect) && guard++ < 120) {
      _rect = Rect.fromLTRB(
        cx + (_rect.left - cx) * 0.97,
        cy + (_rect.top - cy) * 0.97,
        cx + (_rect.right - cx) * 0.97,
        cy + (_rect.bottom - cy) * 0.97,
      );
    }
  }

  Rect _insetRect() => Rect.fromLTWH(_cw * 0.05, _ch * 0.05, _cw * 0.9, _ch * 0.9);

  Rect _bboxRect() {
    if (_quad.length != 8) return _insetRect();
    double minX = 1, minY = 1, maxX = 0, maxY = 0;
    for (int i = 0; i < 8; i += 2) {
      minX = math.min(minX, _quad[i]);
      maxX = math.max(maxX, _quad[i]);
      minY = math.min(minY, _quad[i + 1]);
      maxY = math.max(maxY, _quad[i + 1]);
    }
    final r = Rect.fromLTRB(minX * _sw, minY * _sh, maxX * _sw, maxY * _sh);
    if (r.width < _sw * 0.1 || r.height < _sh * 0.1) return _insetRect();
    return r;
  }

  void _fitRectToRatio() {
    final r = _ratio;
    if (r == null) return;
    double w = _rect.width;
    double h = _rect.height;
    if (w / h > r) {
      w = h * r;
    } else {
      h = w / r;
    }
    _rect = Rect.fromCenter(center: _rect.center, width: w, height: h);
    _ensureValid();
  }

  void _setAspect(int idx) {
    setState(() {
      _aspectIdx = idx;
      switch (idx) {
        case 0:
          _ratio = null;
          break;
        case 1:
          _ratio = _rect.width / _rect.height;
          break;
        case 2:
          _ratio = 1.0;
          break;
        case 3:
          _ratio = 2 / 3;
          break;
        case 4:
          _ratio = 3 / 2;
          break;
        default:
          _ratio = 1 / 1.4142;
      }
      _fitRectToRatio();
    });
  }

  void _switchMode(_CropMode m) {
    if (m == _mode) return;
    setState(() {
      _mode = m;
      if (m == _CropMode.rect) {
        _turns = 0;
        _angle = 0;
        _aspectIdx = 0;
        _ratio = null;
        _rect = _bboxRect();
      }
    });
  }

  void _rotate90() {
    setState(() {
      _turns = (_turns + 1) % 4;
      _rect = _insetRect();
      _fitRectToRatio();
      _ensureValid();
    });
  }

  Rect _resizeRect(Rect r, int handle, Offset d, double minS) {
    final cw = _cw;
    final ch = _ch;
    final ratio = _ratio;
    double l = r.left, t = r.top, rt = r.right, b = r.bottom;
    final movesL = handle == 0 || handle == 6 || handle == 7;
    final movesR = handle == 2 || handle == 3 || handle == 4;
    final movesT = handle == 0 || handle == 1 || handle == 2;
    final movesB = handle == 4 || handle == 5 || handle == 6;

    if (ratio == null) {
      if (movesL) l = (l + d.dx).clamp(0.0, rt - minS).toDouble();
      if (movesR) rt = (rt + d.dx).clamp(l + minS, cw).toDouble();
      if (movesT) t = (t + d.dy).clamp(0.0, b - minS).toDouble();
      if (movesB) b = (b + d.dy).clamp(t + minS, ch).toDouble();
      return Rect.fromLTRB(l, t, rt, b);
    }

    final isCorner = (movesL || movesR) && (movesT || movesB);
    if (isCorner) {
      final ax = movesL ? r.right : r.left;
      final ay = movesT ? r.bottom : r.top;
      final dirX = movesL ? -1.0 : 1.0;
      final dirY = movesT ? -1.0 : 1.0;
      final px = (movesL ? r.left : r.right) + d.dx;
      final maxW = math.min(dirX > 0 ? cw - ax : ax, (dirY > 0 ? ch - ay : ay) * ratio);
      if (maxW < 1) return r;
      final w = (dirX * (px - ax)).clamp(math.min(minS, maxW), maxW).toDouble();
      final h = w / ratio;
      return Rect.fromPoints(Offset(ax, ay), Offset(ax + dirX * w, ay + dirY * h));
    }

    final cxm = (r.left + r.right) / 2;
    final cym = (r.top + r.bottom) / 2;
    if (movesL || movesR) {
      final avail = movesR ? cw - r.left : r.right;
      final maxW = math.min(avail, 2 * math.min(cym, ch - cym) * ratio);
      if (maxW < 1) return r;
      final w = (r.width + (movesR ? d.dx : -d.dx)).clamp(math.min(minS, maxW), maxW).toDouble();
      final h = w / ratio;
      final left = movesR ? r.left : r.right - w;
      return Rect.fromLTWH(left, cym - h / 2, w, h);
    }
    final avail = movesB ? ch - r.top : r.bottom;
    final maxH = math.min(avail, 2 * math.min(cxm, cw - cxm) / ratio);
    if (maxH < 1) return r;
    final h = (r.height + (movesB ? d.dy : -d.dy)).clamp(math.min(minS, maxH), maxH).toDouble();
    final w = h * ratio;
    final top = movesB ? r.top : r.bottom - h;
    return Rect.fromLTWH(cxm - w / 2, top, w, h);
  }

  void _onHandleDrag(int handle, Offset d) {
    final minS = math.min(_cw, _ch) * 0.08;
    final next = _resizeRect(_rect, handle, d, minS);
    if (next.width < 1 || next.height < 1) return;
    if (_isValid(next)) {
      setState(() => _rect = next);
    }
  }

  void _onMoveRect(Offset d) {
    final w = _rect.width;
    final h = _rect.height;
    final left = (_rect.left + d.dx).clamp(0.0, _cw - w).toDouble();
    final top = (_rect.top + d.dy).clamp(0.0, _ch - h).toDouble();
    final next = Rect.fromLTWH(left, top, w, h);
    if (_isValid(next)) {
      setState(() => _rect = next);
    }
  }

  // ---------------- التأكيد / الإلغاء ----------------

  void _confirm() {
    final provider = context.read<AppProvider>();
    if (_mode == _CropMode.perspective) {
      provider.updateScanPage(widget.pageId, corners: List<double>.from(_quad));
    } else {
      final pts = [_rect.topLeft, _rect.topRight, _rect.bottomRight, _rect.bottomLeft];
      final corners = <double>[];
      for (final p in pts) {
        final n = _toSourceNorm(p);
        corners.add(n.dx.clamp(0.0, 1.0).toDouble());
        corners.add(n.dy.clamp(0.0, 1.0).toDouble());
      }
      // اللف اتحسب جوه الأركان، فبنصفّر لف الصفحة
      provider.updateScanPage(widget.pageId, corners: corners, turns: 0);
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    if (page == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('قص')),
        body: const Center(child: Text('الصفحة دي مش موجودة')),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<_CropMode>(
                  segments: const [
                    ButtonSegment<_CropMode>(
                      value: _CropMode.perspective,
                      label: Text('حواف المستند'),
                      icon: Icon(Icons.crop_free),
                    ),
                    ButtonSegment<_CropMode>(
                      value: _CropMode.rect,
                      label: Text('قص مستطيل'),
                      icon: Icon(Icons.crop),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => _switchMode(s.first),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return _mode == _CropMode.perspective
                        ? _buildPerspective(page, constraints)
                        : _buildRect(page, constraints);
                  },
                ),
              ),
            ),
            _buildControls(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    iconSize: 32,
                    tooltip: 'إلغاء',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                  const Text('قص', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  IconButton(
                    iconSize: 32,
                    tooltip: 'تأكيد',
                    icon: const Icon(Icons.check, color: Color(0xFF10B981)),
                    onPressed: _confirm,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- وضع المنظور ----------------
  Widget _buildPerspective(ScanPage page, BoxConstraints constraints) {
    final aspect = page.sourceWidth / page.sourceHeight;
    double w = constraints.maxWidth;
    double h = w / aspect;
    if (h > constraints.maxHeight) {
      h = constraints.maxHeight;
      w = h * aspect;
    }
    return Center(
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: Image.memory(page.sourceBytes, fit: BoxFit.fill)),
            Positioned.fill(child: CustomPaint(painter: _QuadPainter(_quad))),
            for (int i = 0; i < 4; i++) _quadHandle(i, w, h),
          ],
        ),
      ),
    );
  }

  Widget _quadHandle(int i, double w, double h) {
    final cx = _quad[i * 2] * w;
    final cy = _quad[i * 2 + 1] * h;
    return Positioned(
      left: cx - 24,
      top: cy - 24,
      width: 48,
      height: 48,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) {
          setState(() {
            _quad[i * 2] = (_quad[i * 2] + d.delta.dx / w).clamp(0.0, 1.0).toDouble();
            _quad[i * 2 + 1] = (_quad[i * 2 + 1] + d.delta.dy / h).clamp(0.0, 1.0).toDouble();
          });
        },
        child: Center(
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withValues(alpha: 0.45),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------- وضع المستطيل ----------------
  Widget _buildRect(ScanPage page, BoxConstraints constraints) {
    final cw = _cw;
    final ch = _ch;
    final aspect = cw / ch;
    double w = constraints.maxWidth;
    double h = w / aspect;
    if (h > constraints.maxHeight) {
      h = constraints.maxHeight;
      w = h * aspect;
    }
    final s = w / cw;
    final theta = (_turns * 90 + _angle) * math.pi / 180;
    final r = Rect.fromLTRB(_rect.left * s, _rect.top * s, _rect.right * s, _rect.bottom * s);

    final handlePoints = <Offset>[
      r.topLeft,
      Offset(r.center.dx, r.top),
      r.topRight,
      Offset(r.right, r.center.dy),
      r.bottomRight,
      Offset(r.center.dx, r.bottom),
      r.bottomLeft,
      Offset(r.left, r.center.dy),
    ];

    return Center(
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRect(
                child: Container(
                  color: Colors.black,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: (w - _sw * s) / 2,
                        top: (h - _sh * s) / 2,
                        width: _sw * s,
                        height: _sh * s,
                        child: Transform.rotate(
                          angle: theta,
                          child: Image.memory(page.sourceBytes, fit: BoxFit.fill),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(child: CustomPaint(painter: _RectPainter(r))),
            Positioned.fromRect(
              rect: r,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanUpdate: (d) => _onMoveRect(d.delta / s),
              ),
            ),
            for (int i = 0; i < 8; i++)
              Positioned(
                left: handlePoints[i].dx - 22,
                top: handlePoints[i].dy - 22,
                width: 44,
                height: 44,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => _onHandleDrag(i, d.delta / s),
                  child: Center(
                    child: Container(
                      width: i.isEven ? 16 : 12,
                      height: i.isEven ? 16 : 12,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(i.isEven ? 3 : 6),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------- أدوات التحكم ----------------
  Widget _buildControls() {
    if (_mode == _CropMode.perspective) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'اسحب الدوائر الزرقاء لتتطابق مع أركان المستند الأربعة',
              style: TextStyle(color: Colors.grey, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _quad = List<double>.from(_initialQuad)),
                    child: const Text('إعادة الاكتشاف التلقائي'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _quad = List<double>.from(ScannerService.fullCorners)),
                    child: const Text('الصورة كاملة'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${_angle.round()}°',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w300),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'لف 90 درجة',
                icon: const Icon(Icons.rotate_right),
                onPressed: _rotate90,
              ),
              Expanded(
                child: Slider(
                  value: _angle,
                  min: -45,
                  max: 45,
                  onChanged: (v) {
                    setState(() {
                      _angle = v;
                      _ensureValid();
                    });
                  },
                ),
              ),
              IconButton(
                tooltip: 'تصفير الميل',
                icon: const Icon(Icons.restart_alt),
                onPressed: () {
                  setState(() {
                    _angle = 0;
                    _ensureValid();
                  });
                },
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (int i = 0; i < _aspectLabels.length; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(_aspectLabels[i]),
                      selected: _aspectIdx == i,
                      onSelected: (_) => _setAspect(i),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  final List<double> c;

  _QuadPainter(this.c);

  @override
  void paint(Canvas canvas, Size size) {
    if (c.length != 8) return;
    final path = Path()
      ..moveTo(c[0] * size.width, c[1] * size.height)
      ..lineTo(c[2] * size.width, c[3] * size.height)
      ..lineTo(c[4] * size.width, c[5] * size.height)
      ..lineTo(c[6] * size.width, c[7] * size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x333B82F6)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF3B82F6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _QuadPainter oldDelegate) => true;
}

class _RectPainter extends CustomPainter {
  final Rect rect;

  _RectPainter(this.rect);

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRect(rect);
    canvas.drawPath(
      Path.combine(PathOperation.difference, full, hole),
      Paint()..color = const Color(0x99000000),
    );
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (int i = 1; i < 3; i++) {
      final x = rect.left + rect.width * i / 3;
      final y = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), line);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), line);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _RectPainter oldDelegate) => oldDelegate.rect != rect;
}
