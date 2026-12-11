import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:planeje/dashboard/pages/dashboard.dart';
import 'package:planeje/dashboard/utils/check_setting.dart';
import 'package:planeje/dashboard/utils/find_revision.dart';
import 'package:planeje/dashboard/controller/reviser_notifier.dart';
import 'package:planeje/goal/pages/list_goal/page/list_goal.dart';
import 'package:planeje/quiz_revision/pages/list_quiz/page/list_quiz.dart';
import 'package:planeje/revision_theme/pages/list_revision_theme/page/list_revision_theme.dart';
import 'package:planeje/settings/pages/setting_page.dart';
import 'package:planeje/widgets/desktop_sidebar.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  void reloadPage() => setState(() {});

  final ReviserNotifier reviserNotifier = ReviserNotifier();

  int _selectedIndex = 0;

  bool get _isDesktop => !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

  static const List<DesktopSidebarItem> _navigationItems = <DesktopSidebarItem>[
    DesktopSidebarItem(icon: Icons.home, label: 'Home'),
    DesktopSidebarItem(icon: Icons.school, label: 'Revisão'),
    DesktopSidebarItem(icon: Icons.outlined_flag, label: 'Meta'),
    DesktopSidebarItem(icon: Icons.ballot, label: 'Quiz'),
    DesktopSidebarItem(icon: Icons.settings, label: 'Configuração'),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  final List<Widget> _screen = [const Dashboard(), const ListRevisionTheme(), ListGoal(), const ListQuiz(), SettingPage()];

  @override
  void initState() {
    super.initState();
    CheckSetting().checkRealize();
    CheckSetting().checkNext();

    GetDelayedRevision(reviserNotifier).getRevision();
    GetCompletedRevision(reviserNotifier).getRevision();
  }

  @override
  Widget build(BuildContext context) {
    if (_isDesktop) {
      return Scaffold(
        backgroundColor: const Color(0xffffffff),
        body: Row(
          children: [
            DesktopSidebar(
              items: _navigationItems,
              selectedIndex: _selectedIndex,
              onItemTapped: _onItemTapped,
            ),
            const VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE0E0E0)),
            Expanded(child: _screen[_selectedIndex]),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xffffffff),
      body: _screen[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        items: _navigationItems
            .map((item) => BottomNavigationBarItem(icon: Icon(item.icon), label: item.label))
            .toList(),
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.black87,
        unselectedItemColor: Colors.grey,
        onTap: _onItemTapped,
      ),
    );
  }
}
