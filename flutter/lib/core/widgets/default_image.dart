import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../constants/default_images.dart';

/// Shows the requested image and a real photographic fallback instead of
/// leaving an empty grey image container when a URL is missing or broken.
class DefaultImage extends StatelessWidget {
  const DefaultImage({
    super.key,
    required this.imageUrl,
    required this.fallbackUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  final String? imageUrl;
  final String fallbackUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final validUrl = url != null && url.isNotEmpty;
    Widget image(String source) => CachedNetworkImage(
      imageUrl: source,
      width: width,
      height: height,
      fit: fit,
      placeholder: (_, __) => Image.network(
        fallbackUrl,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => const ColoredBox(
          color: Color(0xFFE8FDF5),
          child: Center(child: Icon(Icons.restaurant, color: Color(0xFF065F46))),
        ),
      ),
      errorWidget: (_, __, ___) => source == fallbackUrl
          ? const ColoredBox(
              color: Color(0xFFE8FDF5),
              child: Center(child: Icon(Icons.restaurant, color: Color(0xFF065F46))),
            )
          : Image.network(
              fallbackUrl,
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: Color(0xFFE8FDF5),
                child: Center(child: Icon(Icons.restaurant, color: Color(0xFF065F46))),
              ),
            ),
    );

    final child = ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: image(validUrl ? url : fallbackUrl),
    );
    return child;
  }
}