import 'package:flutter/material.dart';
import 'dart:math' as math;

class ConfettiPiece {
  late double x;
  late double y;
  late double vx;
  late double vy;
  late double rotation;
  late double rotationVelocity;
  late Color color;
  late double size;

  ConfettiPiece({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.rotationVelocity,
    required this.color,
    required this.size,
  });

  void update(double dt) {
    // Apply gravity
    vy += 200 * dt;

    // Update position
    x += vx * dt;
    y += vy * dt;

    // Update rotation
    rotation += rotationVelocity * dt;

    // Apply drag
    vx *= 0.98;
    vy *= 0.98;
  }
}

class ConfettiEffect extends StatefulWidget {
  final Duration duration;
  final int particleCount;

  const ConfettiEffect({
    super.key,
    this.duration = const Duration(milliseconds: 800),
    this.particleCount = 30,
  });

  @override
  State<ConfettiEffect> createState() => _ConfettiEffectState();
}

class _ConfettiEffectState extends State<ConfettiEffect>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late List<ConfettiPiece> _pieces;
  final List<Color> _colors = [
    Colors.amber,
    Colors.orange,
    Colors.pink,
    Colors.purple,
    Colors.blue,
    Colors.cyan,
    Colors.green,
    Colors.red,
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);
    _initializePieces();
    _controller.forward();
  }

  void _initializePieces() {
    final random = math.Random();
    _pieces = List.generate(widget.particleCount, (index) {
      return ConfettiPiece(
        x: 175 + random.nextDouble() * 50 - 25, // Center ±25px
        y: -20,
        vx: (random.nextDouble() - 0.5) * 300, // Random horizontal velocity
        vy: random.nextDouble() * 100 - 50, // Slight upward initial velocity
        rotation: random.nextDouble() * 2 * math.pi,
        rotationVelocity: (random.nextDouble() - 0.5) * 10,
        color: _colors[random.nextInt(_colors.length)],
        size: random.nextDouble() * 6 + 4, // 4-10px
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final dt = widget.duration.inMilliseconds / 1000 * _controller.value;

        // Reset and update pieces for each frame
        if (_controller.value == 0) {
          _initializePieces();
        } else {
          for (var piece in _pieces) {
            piece.update(dt / _pieces.length);
          }
        }

        return CustomPaint(
          painter: ConfettiPainter(
            pieces: _pieces,
            progress: _controller.value,
          ),
          size: const Size(350, 600),
        );
      },
    );
  }
}

class ConfettiPainter extends CustomPainter {
  final List<ConfettiPiece> pieces;
  final double progress;

  ConfettiPainter({
    required this.pieces,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();

    for (final piece in pieces) {
      // Fade out towards the end
      final opacity = (1 - (piece.y / size.height).clamp(0, 1)).clamp(0, 1);

      paint.color = piece.color.withValues(alpha: opacity * 0.8);

      canvas.save();
      canvas.translate(piece.x, piece.y);
      canvas.rotate(piece.rotation);

      // Draw as a small diamond/square
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: piece.size,
          height: piece.size,
        ),
        paint,
      );

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter oldDelegate) => true;
}
