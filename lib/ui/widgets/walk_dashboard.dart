import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

/// Local recorder UI. No network calls or perpetual animation controllers.
class WalkDashboard extends StatelessWidget {
  const WalkDashboard({super.key, required this.status, required this.steps,
    required this.distanceMeters, required this.activeMs, required this.busy,
    required this.signal, required this.onStart, required this.onPause,
    required this.onFinish});
  final String status, signal;
  final int steps, activeMs;
  final double distanceMeters;
  final bool busy;
  final VoidCallback onStart, onPause, onFinish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final idle = status == 'IDLE';
    final paused = status == 'PAUSED';
    final seconds = activeMs ~/ 1000;
    final duration = '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [colors.surface, Color.alphaBlend(colors.primary.withOpacity(.09), colors.surface)]), borderRadius: BorderRadius.circular(28),
        border: Border.all(color: colors.outlineVariant.withOpacity(.45)),
        boxShadow: const [BoxShadow(color: Color(0x20000000), blurRadius: 24, offset: Offset(0, 8))]),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.gps_fixed_rounded, size: 14, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(signal, style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
          if (!idle) Padding(padding: const EdgeInsets.only(left: 8), child: Text(paused ? 'PAUSED' : 'LIVE',
            style: TextStyle(color: colors.primary, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 24),
        LayoutBuilder(builder: (context, box) {
          final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
          final metrics = [
            _Metric(label: 'Distance · km', value: (distanceMeters / 1000).toStringAsFixed(2), prominent: true),
            _Metric(label: 'Steps', value: '$steps'),
            _Metric(label: 'Active time', value: duration),
          ];
          if (largeText || box.maxWidth < 270) {
            return Wrap(spacing: 24, runSpacing: 14, children: metrics);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(flex: 5, child: metrics[0]),
            Expanded(flex: 4, child: metrics[1]),
            Expanded(flex: 4, child: metrics[2]),
          ]);
        }),
        const SizedBox(height: 28),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
          child: idle
            ? SizedBox(key: const ValueKey('start'), width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : onStart,
                icon: busy ? const _Progress() : const Icon(Icons.north_east_rounded, size: 20),
                label: Text(busy ? 'Starting…' : 'Start walk')))
            : LayoutBuilder(key: const ValueKey('recording'), builder: (context, box) {
                final controls = [
                  OutlinedButton.icon(onPressed: busy ? null : onPause,
                    icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 20), label: Text(paused ? 'Resume' : 'Pause')),
                  FilledButton.icon(onPressed: busy ? null : onFinish,
                    icon: busy ? const _Progress() : const Icon(Icons.stop_rounded, size: 20), label: Text(busy ? 'Saving…' : 'Finish')),
                ];
                if (box.maxWidth < 280 || MediaQuery.textScalerOf(context).scale(14) > 22) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [controls[0], const SizedBox(height: 8), controls[1]]);
                }
                return Row(children: [Expanded(child: controls[0]), const SizedBox(width: 12), Expanded(child: controls[1])]);
              }),
        ),
      ]),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();
  @override Widget build(BuildContext context) => const SizedBox.square(dimension: 18,
    child: CircularProgressIndicator(strokeWidth: 2));
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.prominent = false});
  final String label, value;
  final bool prominent;
  @override Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height: 6),
      Text(value, style: TextStyle(fontSize: prominent ? 32 : 24, fontWeight: FontWeight.w600,
        height: 1.1, letterSpacing: -1, fontFeatures: const [FontFeature.tabularFigures()])),
    ]);
}

class MapControlButton extends StatelessWidget {
  const MapControlButton({super.key, required this.tooltip, required this.icon,
    required this.onPressed, this.selected = false, this.loading = false});
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool selected, loading;
  @override Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
      decoration: BoxDecoration(color: selected ? colors.primary.withOpacity(.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(15)),
      child: IconButton(tooltip: tooltip, isSelected: selected,
        color: selected ? colors.primary : colors.onSurface,
        onPressed: loading ? null : onPressed,
        icon: loading ? const _Progress() : Icon(icon, size: 22)),
    ));
  }
}
