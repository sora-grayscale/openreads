import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_theme.dart';

class AnimatedStatusButton extends StatelessWidget {
  const AnimatedStatusButton({
    super.key,
    required Duration duration,
    required this.height,
    required this.width,
    required this.onPressed,
    required this.icon,
    required this.text,
    required this.isSelected,
  }) : _duration = duration;

  final Duration _duration;

  final double height;
  final double width;
  final Function() onPressed;
  final IconData icon;
  final String text;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: _duration,
      height: height,
      width: width,
      alignment: Alignment.center,
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cornerRadius),
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withOpacity(0.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            // the icon and the name shrink together, so big text
            // fits the height too
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      color: isSelected
                          ? Theme.of(context).colorScheme.onPrimary
                          : null,
                    ),
                    Text(
                      text,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        color: isSelected
                            ? Theme.of(context).colorScheme.onPrimary
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
