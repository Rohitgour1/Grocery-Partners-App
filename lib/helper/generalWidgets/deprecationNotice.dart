import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';

class DeprecationNotice extends StatelessWidget {
  final String jsonKey;

  const DeprecationNotice({super.key, required this.jsonKey});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: ColorsRes.appColor.withValues(alpha: 0.12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 18, color: ColorsRes.appColor),
          getSizedBox(width: 8),
          Expanded(
            child: CustomTextLabel(
              jsonKey: jsonKey,
              style: TextStyle(
                color: ColorsRes.appColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
