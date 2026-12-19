import 'dart:io';
import 'package:flutter/material.dart';

class TigerReferenceImage extends StatelessWidget {
  const TigerReferenceImage({
    super.key,
    required this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.tigerId,
    this.commonName,
    this.flankSide,
  });

  final String? imagePath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final String? tigerId;
  final String? commonName;
  final String? flankSide;

  static const Color gold = Color(0xFFE5A93C);
  static const Color deepGreen = Color(0xFF162A20);
  static const Color mutedGrey = Color(0xFFA3A39B);

  @override
  Widget build(BuildContext context) {
    final br = borderRadius ?? BorderRadius.circular(12);

    Widget imageWidget = _buildResolvedImage();

    return ClipRRect(
      borderRadius: br,
      child: SizedBox(
        width: width,
        height: height,
        child: imageWidget,
      ),
    );
  }

  Widget _buildResolvedImage() {
    final path = imagePath?.trim();

    // Known generic placeholder — show meaningful fallback with tiger metadata instead
    const genericPlaceholder = 'assets/images/tiger.jpeg';

    if (path == null || path.isEmpty || path == genericPlaceholder) {
      return _buildFallback();
    }

    // 1. Asset path
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      );
    }

    // 1b. Relative catalog path mapping
    if (path.startsWith('data/catalog/') || path.startsWith('catalog/')) {
      final mappedPath = path.startsWith('data/catalog/')
          ? path.replaceFirst('data/catalog/', 'assets/tiger_db_photo/')
          : path.replaceFirst('catalog/', 'assets/tiger_db_photo/');
      return Image.asset(
        mappedPath,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      );
    }

    // 2. Network URL
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      );
    }

    // 3. Local filesystem path
    try {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (context, error, stackTrace) => _buildFallback(),
        );
      }
    } catch (_) {
      // Ignore filesystem probe error
    }

    // 4. Path couldn't be resolved — show meaningful fallback
    return _buildFallback();
  }

  Widget _buildFallback() {
    return Container(
      width: width,
      height: height,
      color: Colors.black.withValues(alpha: 0.5),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.pets_rounded,
              size: 28,
              color: gold,
            ),
            if (tigerId != null || commonName != null) ...[
              const SizedBox(height: 6),
              Text(
                tigerId ?? commonName ?? '',
                style: const TextStyle(
                  color: gold,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
            ],
            if (flankSide != null && flankSide!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                flankSide!.toUpperCase(),
                style: const TextStyle(
                  color: mutedGrey,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
