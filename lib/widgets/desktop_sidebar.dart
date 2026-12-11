import 'package:flutter/material.dart';

class DesktopSidebarItem {
  const DesktopSidebarItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

class DesktopSidebar extends StatefulWidget {
  const DesktopSidebar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onItemTapped,
  });

  final List<DesktopSidebarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemTapped;

  @override
  State<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends State<DesktopSidebar> {
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInOut,
      width: _isExpanded ? 220 : 72,
      color: const Color(0xFFFAFAFA),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool showLabels = constraints.maxWidth >= 140;

          return Column(
            children: [
              SizedBox(
                height: 56,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: showLabels ? 16 : 8),
                  child: Row(
                    mainAxisAlignment: showLabels ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
                    children: [
                      if (showLabels)
                        Expanded(
                          child: Row(
                            children: [
                              Image.asset('assets/icon.png', width: 26, height: 26),
                              const SizedBox(width: 10),
                              const Flexible(
                                child: Text(
                                  'Planeje',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      IconButton(
                        tooltip: _isExpanded ? 'Recolher menu' : 'Expandir menu',
                        onPressed: () => setState(() => _isExpanded = !_isExpanded),
                        icon: Icon(
                          _isExpanded ? Icons.menu_open : Icons.menu,
                          color: Colors.black54,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFEAEAEA)),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  itemCount: widget.items.length,
                  itemBuilder: (context, index) {
                    final DesktopSidebarItem item = widget.items[index];
                    final bool isSelected = index == widget.selectedIndex;

                    final Widget tile = Material(
                      color: isSelected ? Colors.black.withValues(alpha: 0.07) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => widget.onItemTapped(index),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: showLabels ? 12 : 0,
                            vertical: 12,
                          ),
                          child: Row(
                            mainAxisAlignment: showLabels ? MainAxisAlignment.start : MainAxisAlignment.center,
                            children: [
                              Icon(
                                item.icon,
                                size: 22,
                                color: isSelected ? Colors.black87 : Colors.grey,
                              ),
                              if (showLabels) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    item.label,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                      color: isSelected ? Colors.black87 : Colors.black54,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: showLabels ? tile : Tooltip(message: item.label, child: tile),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
