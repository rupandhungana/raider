import 'package:flutter/material.dart';

import '../../domain/models/app_settings.dart';
import '../theme.dart';

/// A render of the rider's motorcycle, or the bike symbol for models without one.
class BikePicture extends StatelessWidget {
  const BikePicture({super.key, required this.model, this.height = 150});

  final BikeModel model;
  final double height;

  @override
  Widget build(BuildContext context) {
    final image = model.image;
    return Semantics(
      label: 'Your ${model.label}',
      image: true,
      child: SizedBox(
        height: height,
        child: image == null
            ? Icon(Icons.two_wheeler_rounded, size: height * 0.75, color: context.resolve(AppColors.tertiaryLabel))
            : Image.asset(image, fit: BoxFit.contain),
      ),
    );
  }
}
