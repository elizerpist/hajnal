import 'package:flutter/material.dart';
import '../../../core/theme/water_visual.dart';

class RewardPage extends StatefulWidget {
  const RewardPage({super.key, required this.asset, this.onPresented});
  final String asset;
  final VoidCallback? onPresented;
  @override
  State<RewardPage> createState() => RewardPageState();
}

class RewardPageState extends State<RewardPage> {
  bool presented = false;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            widget.asset,
            fit: BoxFit.cover,
            cacheWidth: (size.width * ratio).ceil(),
            cacheHeight: (size.height * ratio).ceil(),
            frameBuilder: (context, child, frame, _) {
              if (frame != null && !presented && widget.onPresented != null) {
                presented = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) widget.onPresented?.call();
                });
              }
              return child;
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Material(
                  color: WaterVisual.rewardBackdrop,
                  shape: const CircleBorder(),
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Vissza',
                    color: WaterVisual.rewardIcon,
                    icon: const Icon(Icons.arrow_back),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
