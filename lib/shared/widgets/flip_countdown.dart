import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../l10n/app_localizations.dart';

/// Authentic mechanical desk-calendar split-flap countdown for target exams & daily deadlines.
class FlipCountdown extends StatefulWidget {
  const FlipCountdown({
    super.key,
    required this.targetDate,
    required this.daysRemaining,
    this.headerLabel,
    this.timezoneLabel,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// ISO date published by the server (a date-only string is accepted too).
  final String? targetDate;

  /// Server-published days remaining, used when no target date is available.
  final int? daysRemaining;

  final String? headerLabel;
  final String? timezoneLabel;

  /// Injectable only so a widget test can hold the clock still.
  final DateTime Function() _now;

  @override
  State<FlipCountdown> createState() => _FlipCountdownState();
}

class _FlipCountdownState extends State<FlipCountdown> {
  Timer? _timer;
  late DateTime? _target;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _target = _resolveTarget();
    _remaining = _timeLeft();
    if (_remaining > Duration.zero) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  @override
  void didUpdateWidget(covariant FlipCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetDate != widget.targetDate ||
        oldWidget.daysRemaining != widget.daysRemaining) {
      _target = _resolveTarget();
      _remaining = _timeLeft();
      _timer?.cancel();
      _timer = null;
      if (_remaining > Duration.zero) {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
    }
  }

  DateTime? _resolveTarget() {
    final iso = DateTime.tryParse(widget.targetDate?.trim() ?? '');
    if (iso != null) return iso;
    final days = widget.daysRemaining;
    if (days == null) return null;
    return widget._now().add(Duration(days: days));
  }

  Duration _timeLeft() {
    final target = _target;
    if (target == null) return Duration.zero;
    final left = target.difference(widget._now());
    return left.isNegative ? Duration.zero : left;
  }

  void _tick() {
    final next = _timeLeft();
    if (next == _remaining) return;
    setState(() => _remaining = next);
    if (next == Duration.zero) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final theme = Theme.of(context);
    final parts = _partsOf(_remaining);
    final caption = l10n.eiceCountdownParts(
      parts[0],
      parts[1],
      parts[2],
      parts[3],
    );
    final unitLabels = <String>[
      l10n.countdownDays,
      l10n.countdownHours,
      l10n.countdownMinutes,
      l10n.countdownSeconds,
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.headerLabel ?? l10n.eiceExamIn(caption),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (widget.timezoneLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brand.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    l10n.flipClockTimezoneBadge(widget.timezoneLabel!),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brand,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (int i = 0; i < parts.length; i++)
                _MechanicalFlipUnit(
                  value: parts[i],
                  label: unitLabels[i],
                  animate: !reduceMotion,
                ),
            ],
          ),
        ],
      ),
    );
  }

  static List<String> _partsOf(Duration value) {
    final days = value.inDays;
    final hours = value.inHours % 24;
    final minutes = value.inMinutes % 60;
    final seconds = value.inSeconds % 60;
    return <String>[
      _twoDigits(days),
      _twoDigits(hours),
      _twoDigits(minutes),
      _twoDigits(seconds),
    ];
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');
}

/// Compact split-flap MM:SS / HH:MM:SS timer for live quiz and exam headers.
class FlipTimerClock extends StatelessWidget {
  const FlipTimerClock({
    super.key,
    required this.secondsLeft,
    this.urgentSeconds = 60,
    this.warningSeconds = 180,
  });

  final int secondsLeft;
  final int urgentSeconds;
  final int warningSeconds;

  @override
  Widget build(BuildContext context) {
    final safe = secondsLeft < 0 ? 0 : secondsLeft;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final accent = safe <= urgentSeconds
        ? AppColors.wrongRed
        : safe <= warningSeconds
        ? AppColors.xpGold
        : AppColors.brand;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hours > 0) ...[
          _MechanicalFlipUnit(
            value: hours.toString().padLeft(2, '0'),
            animate: !reduceMotion,
            compact: true,
            accentColor: accent,
          ),
          Text(
            ':',
            style: TextStyle(fontWeight: FontWeight.w900, color: accent),
          ),
        ],
        _MechanicalFlipUnit(
          value: minutes.toString().padLeft(2, '0'),
          animate: !reduceMotion,
          compact: true,
          accentColor: accent,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            ':',
            style: TextStyle(fontWeight: FontWeight.w900, color: accent),
          ),
        ),
        _MechanicalFlipUnit(
          value: seconds.toString().padLeft(2, '0'),
          animate: !reduceMotion,
          compact: true,
          accentColor: accent,
        ),
      ],
    );
  }
}

class _MechanicalFlipUnit extends StatelessWidget {
  const _MechanicalFlipUnit({
    required this.value,
    required this.animate,
    this.label,
    this.compact = false,
    this.accentColor,
  });

  final String value;
  final String? label;
  final bool animate;
  final bool compact;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardTop = isDark ? const Color(0xFF23283A) : const Color(0xFF262C3E);
    final cardTopRim = isDark
        ? const Color(0xFF2D3348)
        : const Color(0xFF30374C);
    final cardBottom = isDark
        ? const Color(0xFF141824)
        : const Color(0xFF171B27);
    final borderColor =
        accentColor?.withValues(alpha: 0.72) ??
        (isDark ? const Color(0xFF3A4259) : const Color(0xFF32394D));
    const digitColor = Colors.white;

    final width = compact ? 30.0 : 54.0;
    final height = compact ? 28.0 : 50.0;

    final face = Container(
      key: ValueKey<String>(value),
      width: width,
      height: height,
      padding: EdgeInsets.only(bottom: compact ? 1.5 : 2.5),
      decoration: BoxDecoration(
        color: borderColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(compact ? 7 : 12),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: (accentColor ?? Colors.black).withValues(
              alpha: compact ? 0.2 : 0.26,
            ),
            blurRadius: compact ? 4 : 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(compact ? 5.5 : 10.5),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [cardTopRim, cardTop],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(cardBottom, Colors.black, 0.22)!,
                          cardBottom,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: compact ? 13 : 20,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: digitColor,
                height: 1,
              ),
            ),
            // Mechanical center split groove
            Positioned(
              left: 0,
              right: 0,
              top: (height / 2) - 1.5,
              child: Container(
                height: compact ? 1.5 : 2.0,
                color: Colors.black.withValues(alpha: 0.65),
              ),
            ),
            // Side hinge pins on both full and compact tiles
            Positioned(
              left: 0,
              top: (height / 2) - (compact ? 2.5 : 4.5),
              child: Container(
                width: compact ? 2 : 3.5,
                height: compact ? 5 : 9,
                decoration: BoxDecoration(
                  color: Colors.white30,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(2),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: (height / 2) - (compact ? 2.5 : 4.5),
              child: Container(
                width: compact ? 2 : 3.5,
                height: compact ? 5 : 9,
                decoration: BoxDecoration(
                  color: Colors.white30,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(2),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final animatedFace = !animate
        ? face
        : AnimatedSwitcher(
            duration: AppMotion.base,
            switchInCurve: AppMotion.easeOut,
            switchOutCurve: AppMotion.easeInOut,
            transitionBuilder: (child, animation) {
              return AnimatedBuilder(
                animation: animation,
                child: child,
                builder: (context, builtChild) {
                  final tilt = (1.0 - animation.value) * 1.45;
                  return Transform(
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.003)
                      ..rotateX(tilt),
                    alignment: Alignment.center,
                    child: Opacity(
                      opacity: animation.value.clamp(0.15, 1.0),
                      child: builtChild,
                    ),
                  );
                },
              );
            },
            child: face,
          );

    if (label == null) {
      return animatedFace;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact)
          SizedBox(
            width: 30,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 4,
                  height: 5,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Container(
                  width: 4,
                  height: 5,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        animatedFace,
        const SizedBox(height: 4),
        Text(
          label!,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
