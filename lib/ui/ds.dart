import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// KEEP90 デザインシステム（色・文字・部品）
/// 墨（ink）とスタンプの朱（ember）を軸に、白いカードとやわらかい影で組み立てる。
class K {
  static const ink = Color(0xFF13171C);
  static const ink2 = Color(0xFF2A3039);
  static const ember = Color(0xFFFF5A1F);
  static const ember2 = Color(0xFFFF8A3D);
  static const emberSoft = Color(0xFFFFF0E8);
  static const bg = Color(0xFFF4F5F7);
  static const card = Colors.white;
  static const line = Color(0xFFE7E9ED);
  static const mut = Color(0xFF7A828C);
  static const sub = Color(0xFF4A525C);
  static const green = Color(0xFF16A34A);
  static const blue = Color(0xFF2F6FED);
  static const amber = Color(0xFFE08A00);
  static const violet = Color(0xFF7C4DFF);
  static const pink = Color(0xFFE5487A);

  static const emberGrad = LinearGradient(colors: [ember, ember2], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const inkGrad = LinearGradient(colors: [Color(0xFF13171C), Color(0xFF2B323C)], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static List<BoxShadow> shadow([double o = .06]) => [
        BoxShadow(color: Colors.black.withValues(alpha: o), blurRadius: 18, offset: const Offset(0, 6)),
        BoxShadow(color: Colors.black.withValues(alpha: o * .5), blurRadius: 3, offset: const Offset(0, 1)),
      ];
}

/// 数字・ブランド用の欧文書体（日本語は端末の標準書体）
TextStyle nf(double size, {FontWeight w = FontWeight.w800, Color? color, double? height}) =>
    GoogleFonts.outfit(fontSize: size, fontWeight: w, color: color, height: height ?? 1.0, letterSpacing: -.5);

class T {
  static const display = TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.25, letterSpacing: -.3);
  static const h1 = TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.3);
  static const h2 = TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.35);
  static const title = TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.4);
  static const body = TextStyle(fontSize: 14, height: 1.6, color: K.sub);
  static const cap = TextStyle(fontSize: 12, height: 1.45, color: K.mut);
  static const label = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: K.mut, letterSpacing: .4);
}

/// ブランドマーク（KEEP + 90）
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 20, this.light = false});
  final double size;
  final bool light;
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text('KEEP', style: nf(size, w: FontWeight.w900, color: light ? Colors.white : K.ink)),
      const SizedBox(width: 2),
      Container(
        padding: EdgeInsets.symmetric(horizontal: size * .22, vertical: size * .06),
        decoration: BoxDecoration(gradient: K.emberGrad, borderRadius: BorderRadius.circular(size * .3)),
        child: Text('90', style: nf(size * .92, w: FontWeight.w900, color: Colors.white)),
      ),
    ]);
  }
}

/// 押すと少し沈むタップ領域
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.radius = 22});
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => down = true),
      onTapCancel: () => setState(() => down = false),
      onTapUp: (_) => setState(() => down = false),
      onTap: widget.onTap,
      child: AnimatedScale(scale: down ? .97 : 1, duration: const Duration(milliseconds: 120), child: widget.child),
    );
  }
}

/// 白いカード（枠線ではなく、やわらかい影で浮かせる）
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.gradient, this.margin});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final EdgeInsets? margin;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final box = Container(
      margin: margin ?? const EdgeInsets.only(bottom: 14),
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? (dark ? const Color(0xFF181C22) : K.card)) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: dark ? null : K.shadow(),
        border: dark ? Border.all(color: const Color(0xFF262C34)) : null,
      ),
      child: child,
    );
    return onTap == null ? box : Pressable(onTap: onTap, child: box);
  }
}

/// 見出し（右に「すべて見る」などの操作）
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction, this.icon});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 18, color: K.ember), const SizedBox(width: 6)],
        Expanded(child: Text(title, style: T.h2)),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Row(children: [
              Text(action!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: K.ember)),
              const Icon(Icons.chevron_right, size: 18, color: K.ember),
            ]),
          ),
      ]),
    );
  }
}

/// 色付きの角丸アイコン
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color = K.ember, this.size = 40, this.solid = false});
  final IconData icon;
  final Color color;
  final double size;
  final bool solid;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(size * .32),
      ),
      child: Icon(icon, color: solid ? Colors.white : color, size: size * .52),
    );
  }
}

/// 小さなラベル（ピル型）
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = K.ember, this.icon, this.filled = false});
  final String text;
  final Color color;
  final IconData? icon;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: filled ? color : color.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: filled ? Colors.white : color), const SizedBox(width: 4)],
        Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: filled ? Colors.white : color)),
      ]),
    );
  }
}

/// 主ボタン（朱のグラデーション）
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, this.onPressed, this.icon, this.dark = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Pressable(
      onTap: onPressed,
      radius: 16,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : .4,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: dark ? K.inkGrad : K.emberGrad,
            borderRadius: BorderRadius.circular(16),
            boxShadow: enabled ? [BoxShadow(color: (dark ? K.ink : K.ember).withValues(alpha: .35), blurRadius: 16, offset: const Offset(0, 6))] : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
            if (icon != null) ...[const SizedBox(width: 8), Icon(icon, color: Colors.white, size: 20)],
          ]),
        ),
      ),
    );
  }
}

/// 副ボタン（白地）
class GhostButton extends StatelessWidget {
  const GhostButton(this.label, {super.key, this.onPressed, this.icon, this.color});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? K.ink;
    return Pressable(
      onTap: onPressed,
      radius: 14,
      child: Opacity(
        opacity: onPressed == null ? .4 : 1,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: K.line)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, color: c, size: 18), const SizedBox(width: 6)],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(color: c, fontSize: 14, fontWeight: FontWeight.w800))),
          ]),
        ),
      ),
    );
  }
}

/// グラデーションの進捗リング
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.value, this.size = 112, this.stroke = 11, this.track = Colors.white12, required this.child});
  final double value;
  final double size;
  final double stroke;
  final Color track;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _RingPainter(v, stroke, track), child: Center(child: child)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.track);
  final double v;
  final double stroke;
  final Color track;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke);
    if (v <= 0) return;
    final p = Paint()
      ..shader = const SweepGradient(colors: [K.ember2, K.ember, K.ember2], transform: GradientRotation(-math.pi / 2)).createShader(r)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.v != v || old.track != track;
}

/// 押印風のスタンプ（来店した日）
class Stamp extends StatelessWidget {
  const Stamp({super.key, required this.on, required this.label, this.today = false, this.size = 40});
  final bool on;
  final String label;
  final bool today;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (!on) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: today ? K.emberSoft : const Color(0xFFF3F4F6),
          border: today ? Border.all(color: K.ember, width: 1.5) : null,
        ),
        child: Text(label, style: TextStyle(fontSize: size * .3, fontWeight: FontWeight.w700, color: today ? K.ember : K.mut)),
      );
    }
    return Transform.rotate(
      angle: -.22,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: K.ember, width: 2)),
        child: Container(
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: K.emberGrad),
          alignment: Alignment.center,
          child: Icon(Icons.check_rounded, color: Colors.white, size: size * .5),
        ),
      ),
    );
  }
}

/// 背景の装飾（ぼかした光の円）
class Glow extends StatelessWidget {
  const Glow({super.key, this.color = K.ember, this.size = 220, this.opacity = .35});
  final Color color;
  final double size;
  final double opacity;
  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color.withValues(alpha: opacity), color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

/// 導入画面の進み具合（●●○）
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.index, this.count = 3, this.light = false});
  final int index;
  final int count;
  final bool light;
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.only(right: 6),
          width: i == index ? 22 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: i <= index ? K.ember : (light ? Colors.white24 : K.line),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
    ]);
  }
}

/// 頭文字のアバター
class Avatar extends StatelessWidget {
  const Avatar(this.text, {super.key, this.size = 36, this.gradient = K.emberGrad});
  final String text;
  final double size;
  final Gradient gradient;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
      child: Text(text.isEmpty ? '?' : text.substring(0, 1), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: size * .42)),
    );
  }
}
