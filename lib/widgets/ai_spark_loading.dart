import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

enum AiSparkLoadingVariant {
  dots,
  gemini,
}

class AiSparkLoading extends StatefulWidget {
  const AiSparkLoading({
    super.key,
    this.label,
    this.color,
    this.size = 22,
    this.compact = false,
    this.variant = AiSparkLoadingVariant.dots,
  });

  final String? label;
  final Color? color;
  final double size;
  final bool compact;
  final AiSparkLoadingVariant variant;

  @override
  State<AiSparkLoading> createState() => _AiSparkLoadingState();
}

class _AiSparkLoadingState extends State<AiSparkLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedColor = widget.color ?? AppTheme.primary;
    final text = widget.label?.trim() ?? '';

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final indicator = switch (widget.variant) {
          AiSparkLoadingVariant.dots => _AiDotSequence(
              controller: _controller,
              color: resolvedColor,
              dotSize: widget.compact ? widget.size * 0.24 : widget.size * 0.34,
              spacing: widget.compact ? widget.size * 0.16 : widget.size * 0.26,
            ),
          AiSparkLoadingVariant.gemini => _AiGeminiGlyph(
              controller: _controller,
              color: resolvedColor,
              size: widget.size,
              compact: widget.compact,
            ),
        };

        if (widget.compact) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              indicator,
              if (text.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  text,
                  style: TextStyle(
                    color: resolvedColor.withOpacity(0.96),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: widget.size * 0.95,
                vertical: widget.size * 0.82,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.size),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    resolvedColor.withOpacity(0.12),
                    resolvedColor.withOpacity(0.04),
                  ],
                ),
                border: Border.all(
                  color: resolvedColor.withOpacity(0.16),
                ),
                boxShadow: [
                  BoxShadow(
                    color: resolvedColor.withOpacity(0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: indicator,
            ),
            if (text.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSoft(context),
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _AiGeminiGlyph extends StatelessWidget {
  const _AiGeminiGlyph({
    required this.controller,
    required this.color,
    required this.size,
    required this.compact,
  });

  final AnimationController controller;
  final Color color;
  final double size;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pulse = Curves.easeInOut.transform(controller.value);
    final scale = 0.9 + (pulse * 0.16);
    final turn = (pulse - 0.5) * 0.06;
    final glowOpacity = 0.18 + (pulse * 0.24);
    final iconSize = compact ? size * 0.9 : size * 1.1;
    final glyphSize = compact ? size * 1.25 : size * 2.2;

    return SizedBox.square(
      dimension: glyphSize,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: Alignment.center,
                colors: [
                  color.withOpacity(glowOpacity),
                  color.withOpacity(0.02),
                ],
              ),
            ),
          ),
          Center(
            child: Transform.rotate(
              angle: turn,
              child: Transform.scale(
                scale: scale,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: iconSize,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiDotSequence extends StatelessWidget {
  const _AiDotSequence({
    required this.controller,
    required this.color,
    required this.dotSize,
    required this.spacing,
  });

  final AnimationController controller;
  final Color color;
  final double dotSize;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(3, (index) {
        final progress = (controller.value - (index * 0.18)).remainder(1.0);
        final wave = (1 - ((progress - 0.5).abs() * 2)).clamp(0.0, 1.0);
        final scale = 0.76 + (wave * 0.42);
        final opacity = 0.25 + (wave * 0.72);
        final lift = (1 - wave) * 4.5;

        return Padding(
          padding: EdgeInsets.only(right: index == 2 ? 0 : spacing),
          child: Transform.translate(
            offset: Offset(0, lift),
            child: Transform.scale(
              scale: scale,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withOpacity(opacity),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
