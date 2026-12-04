import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';

class FeatureListWidget extends StatelessWidget {
  const FeatureListWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CustomIconWidget(
                iconName: 'star',
                color: AppTheme.warning,
                size: 5.w,
              ),
              SizedBox(width: 3.w),
              Text(
                l10n.featureListTitle,
                style: AppTheme.darkTheme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: 2.h),
          _buildFeatureItem(
            l10n.featureUnlimitedRecordingsTitle,
            l10n.featureUnlimitedRecordingsDesc,
            'mic',
          ),
          _buildFeatureItem(
            l10n.featureCloudSyncTitle,
            l10n.featureCloudSyncDesc,
            'cloud_sync',
          ),
          _buildFeatureItem(
            l10n.featureAudioProcessingTitle,
            l10n.featureAudioProcessingDesc,
            'tune',
          ),
          _buildFeatureItem(
            l10n.featureExportFormatsTitle,
            l10n.featureExportFormatsDesc,
            'file_download',
          ),
          _buildFeatureItem(
            l10n.featureCustomCategoriesTitle,
            l10n.featureCustomCategoriesDesc,
            'folder',
          ),
          _buildFeatureItem(
            l10n.featureAutoBackupTitle,
            l10n.featureAutoBackupDesc,
            'backup',
          ),
          _buildFeatureItem(
            l10n.featurePrioritySupportTitle,
            l10n.featurePrioritySupportDesc,
            'support_agent',
          ),
          _buildFeatureItem(
            l10n.featureAdvancedAnalyticsTitle,
            l10n.featureAdvancedAnalyticsDesc,
            'analytics',
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem(String title, String description, String iconName) {
    return Padding(
      padding: EdgeInsets.only(bottom: 2.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10.w,
            height: 10.w,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: CustomIconWidget(
                iconName: iconName,
                color: AppTheme.primary,
                size: 5.w,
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
                  style: AppTheme.darkTheme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 0.5.h),
                Text(
                  description,
                  style: AppTheme.darkTheme.textTheme.bodySmall?.copyWith(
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
