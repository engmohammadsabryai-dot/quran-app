import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../blocs/kids/kids_garden_cubit.dart';

class VirtualMascotWidget extends StatelessWidget {
  final String mascotName, speechText;
  final MascotEmotion emotion;
  final VoidCallback onTap;
  const VirtualMascotWidget({
    super.key,
    required this.mascotName,
    required this.emotion,
    required this.speechText,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.all(16),
    color: const Color(0xFFF7F3FF),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(40),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: KidsColors.sunnyOrange,
              ),
              child: Text(
                emotion == MascotEmotion.thinking
                    ? '🤔'
                    : emotion == MascotEmotion.celebrating
                    ? '🎉'
                    : '🌟',
                style: const TextStyle(fontSize: 40),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'معك في رحلتك يا $mascotName',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: KidsColors.primaryPurple,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            speechText,
            textAlign: TextAlign.center,
            style: const TextStyle(height: 1.6),
          ),
        ],
      ),
    ),
  );
}
