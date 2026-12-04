import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';

class CustomAlert {
  // The main function to show the alert
  static void show(
      BuildContext context, {
        required String message,
        required String type, // 'success', 'error', or 'warning'
        Duration duration = const Duration(seconds: 3),
      }) {
    // 1. Determine the color based on the type
    Color indicatorColor;
    IconData icon;

    switch (type.toLowerCase()) {
      case 'success':
        indicatorColor = SecureSphereColors.laserGreen;
        icon = Icons.check_circle_outline;
        break;
      case 'error':
        indicatorColor = SecureSphereColors.alertRed;
        icon = Icons.error_outline;
        break;
      case 'warning':
        indicatorColor = SecureSphereColors.amber;
        icon = Icons.warning_amber_rounded;
        break;
      default:
        indicatorColor = SecureSphereColors.pacificBlue;
        icon = Icons.info_outline;
    }

    // 2. Use Overlay to show the custom widget on top of everything
    OverlayState? overlayState = Overlay.of(context);

    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) {
        return _AlertWidget(
          message: message,
          color: indicatorColor,
          icon: icon,
          duration: duration,
          onDismiss: () {
            overlayEntry.remove();
          },
        );
      },
    );

    overlayState.insert(overlayEntry);
  }
}

// Internal widget that handles the animation and design
class _AlertWidget extends StatefulWidget {
  final String message;
  final Color color;
  final IconData icon;
  final Duration duration;
  final VoidCallback onDismiss;

  const _AlertWidget({
    required this.message,
    required this.color,
    required this.icon,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_AlertWidget> createState() => _AlertWidgetState();
}

class _AlertWidgetState extends State<_AlertWidget> {
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    // Auto-dismiss timer
    Future.delayed(widget.duration, () {
      if (mounted) {
        setState(() => _isVisible = false);
        // Wait for the exit animation to finish before removing the overlay
        Future.delayed(const Duration(milliseconds: 300), () {
          widget.onDismiss();
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;
    final topPadding = MediaQuery.of(context).padding.top;

    // 👇 TweenAnimationBuilder is much safer than SlideTransition for Overlays
    return TweenAnimationBuilder<Offset>(
      tween: Tween<Offset>(
        begin: const Offset(0, -2), // Start above the screen
        end: _isVisible ? Offset.zero : const Offset(0, -2), // Slide down or up
      ),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      builder: (context, offset, child) {
        return FractionalTranslation(
          translation: offset,
          child: child,
        );
      },
      child: SafeArea(
        child: Align(
          alignment: isDesktop ? Alignment.topRight : Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(
              top: topPadding > 0 ? 10.0 : 24.0,
              left: 16.0,
              right: 16.0,
            ),
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: isDesktop ? 350 : double.infinity,
                constraints: const BoxConstraints(maxWidth: 500),
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Left colored line
                      Container(
                        width: 4,
                        height: 60, // Fixed height to match content
                        color: widget.color,
                      ),
                      const SizedBox(width: 12),

                      // Icon
                      Icon(widget.icon, color: widget.color, size: 20),
                      const SizedBox(width: 12),

                      // Message text
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
                          child: Text(
                            widget.message,
                            style: const TextStyle(
                              color: SecureSphereColors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}