import 'package:material_ui/material_ui.dart';

/// Resizes the same navigator so changing devices preserves the current page.
class ViewportPreview extends StatefulWidget {
  const ViewportPreview({super.key, required this.child});
  final Widget child;

  @override
  State<ViewportPreview> createState() => _ViewportPreviewState();
}

class _ViewportPreviewState extends State<ViewportPreview> {
  static const devices = <String, Size?>{
    'Browser': null,
    'Small phone': Size(320, 568),
    'iPhone SE': Size(375, 667),
    'iPhone': Size(390, 844),
    'Android': Size(412, 915),
    'Fold cover': Size(344, 882),
    'Fold open': Size(768, 904),
    'iPad': Size(820, 1180),
    'Desktop': Size(1440, 900),
  };
  String selected = 'Browser';
  bool landscape = false;

  @override
  Widget build(BuildContext context) {
    final preset = devices[selected];
    final screen = landscape ? preset?.flipped : preset;
    final theme = Theme.of(context).colorScheme;
    return Material(
      color: theme.surfaceContainerHigh,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        for (final name in devices.keys)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              showCheckmark: false,
                              label: Text(name),
                              selected: selected == name,
                              selectedColor: theme.primary,
                              labelStyle: TextStyle(
                                color: selected == name
                                    ? theme.onPrimary
                                    : theme.onSurface,
                              ),
                              onSelected: (_) => setState(() {
                                selected = name;
                                landscape = false;
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (screen != null)
                  Text('${screen.width.toInt()} × ${screen.height.toInt()}'),
                IconButton(
                  icon: const Icon(
                    Icons.screen_rotation_outlined,
                    semanticLabel: 'Rotate preview',
                  ),
                  onPressed: screen == null
                      ? null
                      : () => setState(() => landscape = !landscape),
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = screen ?? constraints.biggest;
                final media = MediaQuery.of(context);
                return Padding(
                  padding: EdgeInsets.all(screen == null ? 0 : 12),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox.fromSize(
                        size: size,
                        child: ClipRect(
                          child: MediaQuery(
                            data: media.copyWith(size: size),
                            child: widget.child,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
