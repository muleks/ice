import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/providers/providers.dart';

class AppNavigationBar extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  const AppNavigationBar({super.key, required this.currentIndex, this.onTap});

  static const List<String> _routes = [
    '/',
    '/upload',
    '/commitments',
    '/settings',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serverAvailable = ref.watch(serverAvailableProvider);
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      selectedItemColor: Colors.green,
      unselectedItemColor: Colors.grey,
      currentIndex: currentIndex.clamp(0, _routes.length - 1),
      onTap: (index) {
        if (index == currentIndex) return;
        if (onTap != null) {
          onTap!(index);
          return;
        }
        Navigator.pushReplacementNamed(context, _routes[index]);
      },
      items: [
        const BottomNavigationBarItem(
          icon: Icon(Icons.home),
          label: 'Home',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.storefront),
          label: 'Supplies',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.list_alt),
          label: 'Commitments',
        ),
        BottomNavigationBarItem(
          icon: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.settings),
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: serverAvailable ? Colors.green : Colors.red,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
          label: 'Settings',
        ),
      ],
    );
  }
}
