import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ReminderClock extends StatelessWidget {
  const ReminderClock(this.time,
      {super.key, required this.color, this.large = false});
  final DateTime time;
  final Color color;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: time,
      child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            AppTheme.timeLabel(context, time),
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
              fontSize: large ? 88 : 68,
              height: 1,
              letterSpacing: -4,
              color: color,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          )),
    );
  }
}

void showClockDetail(BuildContext context,
    {required DateTime time,
    required DateTime deadline,
    required String title,
    required bool isReminder,
    required ValueNotifier<DateTime> clock}) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 320);
  Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: true,
    barrierColor: Colors.black26,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, animation, _) {
      final colors = Theme.of(context).colorScheme;
      return Stack(children: [
        Positioned.fill(
            child: IgnorePointer(
                child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final blur = animation.value * 7;
            return BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: const SizedBox.expand());
          },
        ))),
        Center(
            child: Dialog(
          backgroundColor: colors.surfaceContainerLow,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(
                      child: Text(
                          isReminder ? 'Waktu pengingat' : 'Tenggat tugas',
                          style: Theme.of(context).textTheme.titleMedium)),
                  IconButton(
                      tooltip: 'Tutup detail',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context)),
                ]),
                const SizedBox(height: 12),
                ReminderClock(time, color: colors.primary, large: true),
                const SizedBox(height: 8),
                ValueListenableBuilder<DateTime>(
                    valueListenable: clock,
                    builder: (context, now, _) {
                      final remaining = time.difference(now);
                      if (remaining <= Duration.zero) {
                        return Text(isReminder
                            ? 'Waktu pengingat telah tiba'
                            : 'Tenggat sudah lewat');
                      }
                      String two(int n) => n.toString().padLeft(2, '0');
                      final days = remaining.inDays;
                      final digits =
                          '${two(remaining.inHours % 24)}:${two(remaining.inMinutes % 60)}:${two(remaining.inSeconds % 60)}';
                      final label = isReminder
                          ? 'Pengingat berbunyi dalam'
                          : 'Waktu menuju tenggat';
                      return Text(
                          '$label\n${days > 0 ? '$days hari ' : ''}$digits',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()]));
                    }),
                const SizedBox(height: 24),
                Text(title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                    'Tenggat · ${MaterialLocalizations.of(context).formatShortDate(deadline)}, ${AppTheme.timeLabel(context, deadline)}',
                    textAlign: TextAlign.center),
              ]),
            ),
          ),
        )),
      ]);
    },
    transitionsBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  ));
}
