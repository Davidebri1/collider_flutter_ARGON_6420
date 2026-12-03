// Documents — Novel rich-text & Word/PDF/Markdown editor inside a spatial glass window.
import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';
import 'html_page.dart';

class DocumentsScreen extends StatelessWidget {
  final VoidCallback onClose;
  final String? fileUrl;
  final String? fileName;

  const DocumentsScreen({super.key, required this.onClose, this.fileUrl, this.fileName});

  String get _src {
    const page = 'assets/assets/html/claude_documents.html';
    if (fileUrl == null) return page;
    return '$page?file=${Uri.encodeQueryComponent(fileUrl!)}&name=${Uri.encodeQueryComponent(fileName ?? '')}';
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final compact = box.maxWidth < 768;
      final w = compact ? (box.maxWidth - 52).clamp(284.0, 352.0) : (box.maxWidth - 80).clamp(420.0, 1100.0);
      final h = compact ? (box.maxHeight * 0.62).clamp(380.0, 520.0) : box.maxHeight - 44;
      return Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Opacity(opacity: t, child: Transform.scale(scale: 0.96 + 0.04 * t, child: child)),
          child: SizedBox(
            width: w,
            height: h,
            child: VGlass(
              material: VMaterial.work,
              radius: 24,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                      color: VColors.glassResting,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              (fileName != null && fileName!.trim().isNotEmpty) ? fileName! : 'Documents',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              style: VType.headline().copyWith(fontSize: 15.0, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 8),
                          VCircleButton(
                            icon: Icons.close_rounded,
                            size: 28,
                            tooltip: 'Close Documents',
                            onTap: onClose,
                          ),
                        ],
                      ),
                    ),
                    Container(height: 0.6, color: const Color(0x1EFFFFFF)),
                    Expanded(child: HtmlPage(src: _src)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
