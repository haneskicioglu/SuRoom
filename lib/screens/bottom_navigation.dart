import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../theme_controller.dart';

class BottomNav extends StatelessWidget {
  final int current;
  final ValueChanged<int> onTap;
  const BottomNav({super.key, required this.current, required this.onTap});

  static const _items = [
    (Icons.home_outlined, 'Home'),
    (Icons.search, 'Search'),
    (Icons.map_outlined, 'Map'),
    (Icons.person_outline, 'My Account'),
  ];


  bool get _d => ThemeController.isDark.value;
  Color get _barBg => _d ? const Color(0xFF2A2A2A) : AppColors.cream;
  Color get _activePill =>
      _d ? const Color(0xFF2A453A) : const Color(0xFFE3EAE6);
  Color get _activeIcon => _d ? const Color(0xFFE1F497) : AppColors.teal;
  Color get _inactiveIcon => _d ? const Color(0xFF67767F) : AppColors.grey;
  Color get _activeLabel => _d ? Colors.white : AppColors.teal;
  Color get _inactiveLabel => _d ? Colors.white : AppColors.grey;


  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _barBg,
        border: _d
            ? const Border(
            top: BorderSide(color: Color(0xFFE0E6E3), width: 1))
            : null,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: List.generate(_items.length, (i) {
              final (icon, label) = _items[i];
              final selected = i == current;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(i),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: selected ? _activePill : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon,
                            color: selected ? _activeIcon : _inactiveIcon,
                            size: 26),
                        const SizedBox(height: 4),
                        Text(label,
                            style: TextStyle(
                                fontSize: 12,
                                color:
                                selected ? _activeLabel : _inactiveLabel,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}