import 'package:flutter/material.dart';

class TabItem {
  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final Widget screen;

  const TabItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    required this.screen,
  });
}
