import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../main.dart';
import '../widgets/bottom_navigation.dart';
import '../pages/home/home_screen.dart';
import '../pages/chats/chats_screen.dart';
import '../pages/profile/profile_screen.dart'; // ← new

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int currentIndex = 0;

  late final List<Widget> pages = [
    const HomeScreen(),
    const ChatsScreen(),
    const WayvMapPlaceholder(),
    const ProfileScreen(), // ← real profile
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

// Keep the Map placeholder for now
class WayvMapPlaceholder extends StatelessWidget {
  const WayvMapPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const SafeArea(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.public_rounded, size: 65, color: Colors.black),
            SizedBox(height: 20),
            Text(
              'WAYV Map',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 10),
            Text(
              'Explore the world and discover new places.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}