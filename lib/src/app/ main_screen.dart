
import 'package:flutter/material.dart';

import '../widgets/bottom_navigation.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int currentIndex = 0;

  final List<Widget> pages = const [
    WayvHomePlaceholder(),
    WayvChatsPlaceholder(),
    WayvMapPlaceholder(),
    WayvProfilePlaceholder(),
  ];

  void onTabChanged(int index) {
    setState(() {
      currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      extendBody: true,

      body: IndexedStack(
        index: currentIndex,
        children: pages,
      ),

      bottomNavigationBar: WayvBottomNavigation(
        currentIndex: currentIndex,
        onTap: onTabChanged,
      ),
    );
  }
}

// HOME PLACEHOLDER

class WayvHomePlaceholder extends StatelessWidget {
  const WayvHomePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderPage(
      icon: Icons.home_rounded,
      title: 'WAYV Home',
      subtitle: 'Discover what the world is sharing.',
    );
  }
}

// CHATS PLACEHOLDER

class WayvChatsPlaceholder extends StatelessWidget {
  const WayvChatsPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderPage(
      icon: Icons.chat_bubble_rounded,
      title: 'WAYV Chats',
      subtitle: 'Your conversations start here.',
    );
  }
}

// MAP PLACEHOLDER

class WayvMapPlaceholder extends StatelessWidget {
  const WayvMapPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderPage(
      icon: Icons.public_rounded,
      title: 'WAYV Map',
      subtitle: 'Explore the world and discover new places.',
    );
  }
}

// PROFILE PLACEHOLDER

class WayvProfilePlaceholder extends StatelessWidget {
  const WayvProfilePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderPage(
      icon: Icons.person_rounded,
      title: 'WAYV Profile',
      subtitle: 'Your identity. Your world.',
    );
  }
}

// REUSABLE PLACEHOLDER

class _PlaceholderPage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _PlaceholderPage({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 65,
                color: Colors.black,
              ),

              const SizedBox(height: 20),

              Text(
                title,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
