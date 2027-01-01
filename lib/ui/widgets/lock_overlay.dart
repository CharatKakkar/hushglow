import 'package:material_ui/material_ui.dart';

import '../../theme/shushbaby_theme.dart';

/// Full-screen accidental-touch lock overlay (PRD FR-6).
/// Blocks all brightness/volume swipes; hold anywhere for 2 seconds to unlock
/// with a dim circular progress ring around the thumb.
class LockOverlay extends StatefulWidget {
  const LockOverlay({
    super.key,
    required this.onUnlock,
  });

  final VoidCallback onUnlock;

  @override
  State<LockOverlay> createState() => _LockOverlayState();
}

class _LockOverlayState extends State<LockOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _holdController;
  Offset? _touchPosition;

  @override
  void initState() {
    super.initState();
    _holdController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onUnlock();
          _holdController.reset();
          if (mounted) {
            setState(() => _touchPosition = null);
          }
        }
      });
  }

  @override
  void dispose() {
    _holdController.dispose();
    super.dispose();
  }

  void _startHold(Offset localPosition) {
    setState(() => _touchPosition = localPosition);
    _holdController.forward(from: 0.0);
  }

  void _cancelHold() {
    if (_holdController.isAnimating) {
      _holdController.stop();
      _holdController.reset();
    }
    if (_touchPosition != null) {
      setState(() => _touchPosition = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Screen locked to prevent accidental touches. Press and hold anywhere for 2 seconds to unlock.',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => _startHold(details.localPosition),
        onTapUp: (_) => _cancelHold(),
        onTapCancel: _cancelHold,
        onPanStart: (details) => _startHold(details.localPosition),
        onPanEnd: (_) => _cancelHold(),
        onPanCancel: _cancelHold,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 56,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: ShushBabyColors.oledBlack.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: ShushBabyColors.cardBorder.withValues(alpha: 0.7),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: ShushBabyColors.textSecondary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Locked • Hold 2s to unlock',
                        style: TextStyle(
                          color: ShushBabyColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_touchPosition != null)
              AnimatedBuilder(
                animation: _holdController,
                builder: (context, _) {
                  return Positioned(
                    left: _touchPosition!.dx - 44,
                    top: _touchPosition!.dy - 44,
                    child: SizedBox(
                      width: 88,
                      height: 88,
                      child: CircularProgressIndicator(
                        value: _holdController.value,
                        strokeWidth: 4,
                        backgroundColor:
                            ShushBabyColors.cardBorder.withValues(alpha: 0.4),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          ShushBabyColors.primaryRed,
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
