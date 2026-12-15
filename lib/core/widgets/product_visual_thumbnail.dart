import 'package:flutter/material.dart';

class ProductVisualThumbnail extends StatelessWidget {
  const ProductVisualThumbnail({
    super.key,
    required this.name,
    this.size = 56,
  });

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final visual = _visualFor(name);
    final radius = BorderRadius.circular(size * 0.22);

    return Semantics(
      label: '${visual.label} visual for $name',
      image: true,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: visual.colors,
          ),
          borderRadius: radius,
          border:
              Border.all(color: visual.colors.first.withValues(alpha: 0.25)),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -size * 0.2,
              right: -size * 0.18,
              child: Container(
                width: size * 0.72,
                height: size * 0.72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
            ),
            Positioned(
              left: size * 0.12,
              bottom: size * 0.1,
              child: Icon(
                visual.detailIcon,
                size: size * 0.28,
                color: Colors.white.withValues(alpha: 0.48),
              ),
            ),
            Center(
              child: Container(
                width: size * 0.62,
                height: size * 0.62,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(size * 0.18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Icon(
                  visual.icon,
                  size: size * 0.38,
                  color: Colors.white,
                ),
              ),
            ),
            Positioned(
              right: size * 0.1,
              bottom: size * 0.1,
              child: Container(
                width: size * 0.14,
                height: size * 0.14,
                decoration: BoxDecoration(
                  color: visual.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static _ProductVisual _visualFor(String value) {
    final name = value.toLowerCase();
    if (_containsAny(name, const [
      'storage',
      'ssd',
      'hdd',
      'memory',
      'ram',
      'drive',
      'nvme',
      'disk',
    ])) {
      return const _ProductVisual(
        label: 'Storage drive',
        colors: [Color(0xFF075985), Color(0xFF0891B2)],
        accent: Color(0xFF67E8F9),
        icon: Icons.memory_rounded,
        detailIcon: Icons.bolt_rounded,
      );
    }
    if (_containsAny(name, const [
      'pcb',
      'controller',
      'board',
      'electronics',
      'circuit',
    ])) {
      return const _ProductVisual(
        label: 'Circuit board',
        colors: [Color(0xFF047857), Color(0xFF0F766E)],
        accent: Color(0xFF6EE7B7),
        icon: Icons.developer_board_rounded,
        detailIcon: Icons.bolt_rounded,
      );
    }
    if (_containsAny(name, const [
      'sensor',
      'optical',
      'camera',
      'lens',
    ])) {
      return const _ProductVisual(
        label: 'Sensor',
        colors: [Color(0xFF4338CA), Color(0xFF7C3AED)],
        accent: Color(0xFFC4B5FD),
        icon: Icons.camera_alt_rounded,
        detailIcon: Icons.center_focus_strong_rounded,
      );
    }
    if (_containsAny(name, const [
      'motor',
      'actuator',
      'mechanical',
      'valve',
      'gear',
    ])) {
      return const _ProductVisual(
        label: 'Machine component',
        colors: [Color(0xFFB45309), Color(0xFF475569)],
        accent: Color(0xFFFCD34D),
        icon: Icons.settings_rounded,
        detailIcon: Icons.precision_manufacturing_rounded,
      );
    }
    if (_containsAny(name, const [
      'cable',
      'connector',
      'harness',
      'batch',
      'kit',
    ])) {
      return const _ProductVisual(
        label: 'Industrial module',
        colors: [Color(0xFF1E3A8A), Color(0xFF0369A1)],
        accent: Color(0xFF7DD3FC),
        icon: Icons.cable_rounded,
        detailIcon: Icons.widgets_rounded,
      );
    }
    return const _ProductVisual(
      label: 'Industrial module',
      colors: [Color(0xFF1E3A8A), Color(0xFF0369A1)],
      accent: Color(0xFF7DD3FC),
      icon: Icons.widgets_rounded,
      detailIcon: Icons.grid_view_rounded,
    );
  }

  static bool _containsAny(String value, List<String> terms) =>
      terms.any(value.contains);
}

class _ProductVisual {
  const _ProductVisual({
    required this.label,
    required this.colors,
    required this.accent,
    required this.icon,
    required this.detailIcon,
  });

  final String label;
  final List<Color> colors;
  final Color accent;
  final IconData icon;
  final IconData detailIcon;
}
