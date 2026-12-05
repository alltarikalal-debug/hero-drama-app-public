import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';

class SubscriptionBenefitsWidget extends StatelessWidget {
  const SubscriptionBenefitsWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.benefitsTitle,
            style: AppTheme.darkTheme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 2.h),
          _buildBenefitCard(
            l10n.benefitProQualityTitle,
            l10n.benefitProQualityDesc,
            'high_quality',
            AppTheme.primary,
          ),
          SizedBox(height: 2.h),
          _buildBenefitCard(
            l10n.benefitNeverLoseTitle,
            l10n.benefitNeverLoseDesc,
            'cloud_done',
            AppTheme.success,
          ),
          SizedBox(height: 2.h),
          _buildBenefitCard(
            l10n.benefitWorkAnywhereTitle,
            l10n.benefitWorkAnywhereDesc,
            'devices',
            AppTheme.warning,
          ),
          SizedBox(height: 2.h),
          _buildBenefitCard(
            l10n.benefitSaveTimeTitle,
            l10n.benefitSaveTimeDesc,
            'savings',
            AppTheme.secondary,
          ),
        ],
      ),
    );
  }

  Widget _buildBenefitCard(
      String title, String description, String iconName, Color color) {
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.1),
            color.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 12.w,
            height: 12.w,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: CustomIconWidget(
                iconName: iconName,
                color: color,
                size: 6.w,
              ),
            ),
          ),
          SizedBox(width: 3.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.darkTheme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                SizedBox(height: 1.h),
                Text(
                  description,
                  style: AppTheme.darkTheme.textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
