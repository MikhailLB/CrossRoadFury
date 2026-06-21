import 'package:flutter/material.dart';

/// A top-down car sprite. Cars drive down a lane; [facingDown] keeps the
/// default orientation, otherwise the sprite is flipped vertically.
class CarActor extends StatelessWidget {
  const CarActor({
    super.key,
    required this.asset,
    required this.width,
    this.facingDown = true,
  });

  final String asset;
  final double width;
  final bool facingDown;

  @override
  Widget build(BuildContext context) {
    Widget car = Image.asset(asset, width: width, fit: BoxFit.contain);
    if (!facingDown) {
      car = Transform.flip(flipY: true, child: car);
    }
    return car;
  }
}
