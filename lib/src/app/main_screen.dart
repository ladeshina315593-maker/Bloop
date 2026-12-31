import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../main.dart';
import '../widgets/bottom_navigation.dart';
import '../pages/home/home_screen.dart';
import '../pages/chats/chats_screen.dart';
import '../pages/map/map_screen.dart';
import '../pages/profile/profile_screen.dart'; // ← new

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int currentIndex = 0;

  // The map loads only after it is opened once, to save data
  bool _mapOpened = false;

  late final List<Widget> pages = [
    const HomeScreen(),
    const ChatsScreen(),
    const SizedBox(), // the map goes here
    const ProfileScreen(), // ← real profile
  ];

  void onTabChanged(int index) {
    setState(() {
      currentIndex = index;
      if (index == 2) _mapOpened = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      extendBody: true,
      body: IndexedStack(
        index: currentIndex,
        children: [
          for (var i = 0; i < pages.length; i++)
            if (i == 2 && _mapOpened)
              // Keep the map above the bottom bar
              const ColoredBox(
                color: Color(0xFF060A1C),
                child: SafeArea(top: false, child: MapScreen()),
              )
            else
              pages[i],
        ],
      ),
      bottomNavigationBar: WayvBottomNavigation(
        currentIndex: currentIndex,
        onTap: onTabChanged,
      ),
    );
  }
}
