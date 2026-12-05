import 'glyph_loader.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

class CustomImageWidget extends StatelessWidget {
  final String? imageUrl;
  final double width;
  final double height;
  final BoxFit fit;

  /// Optional widget to show when the image fails to load.
  /// If null, a default asset image is shown.
  final Widget? errorWidget;

  const CustomImageWidget({
    Key? key,
    required this.imageUrl,
    this.width = 60,
    this.height = 60,
    this.fit = BoxFit.cover,
    this.errorWidget,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return errorWidget ??
          Image.asset('assets/images/no-image.jpg',
              fit: fit, width: width, height: height);
    }
    if (imageUrl!.startsWith('asset:')) {
      return Image.asset(imageUrl!.substring(6),
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (c, e, st) =>
              errorWidget ??
              Image.asset('assets/images/no-image.jpg',
                  fit: fit, width: width, height: height));
    }
    return CachedNetworkImage(
      imageUrl: imageUrl!,
      width: width,
      height: height,
      fit: fit,

      // Use caller-supplied widget if provided, else fallback asset.
      errorWidget: (context, url, error) =>
          errorWidget ??
          Image.asset(
            "assets/images/no-image.jpg",
            fit: fit,
            width: width,
            height: height,
          ),

      placeholder: (context, url) => Container(
        width: width,
        height: height,
        color: Colors.grey[200],
        child: const Center(child: GlyphLoader()),
      ),
    );
  }
}
