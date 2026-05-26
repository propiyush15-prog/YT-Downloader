import 'package:flutter/material.dart';

class GradientBackground extends StatelessWidget {
  final Widget child;

  const GradientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Stack(
      children: [
        // Base background color
        Container(
          color: theme.colorScheme.background,
        ),
        
        // Glowing Mesh Gradient Orbs (Top Left & Bottom Right)
        Positioned.fill(
          child: Opacity(
            opacity: isDark ? 0.15 : 0.08,
            child: Stack(
              children: [
                // Top-Left Glowing Indigo Orb
                Align(
                  alignment: const Alignment(-0.8, -0.8),
                  child: Container(
                    width: 600,
                    height: 600,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          theme.colorScheme.primary,
                          theme.colorScheme.primary.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                // Bottom-Right Glowing Violet Orb
                Align(
                  alignment: const Alignment(0.8, 0.8),
                  child: Container(
                    width: 600,
                    height: 600,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          theme.colorScheme.secondary,
                          theme.colorScheme.secondary.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        
        // Main content
        child,
      ],
    );
  }
}
