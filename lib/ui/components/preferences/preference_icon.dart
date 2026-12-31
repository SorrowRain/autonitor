part of 'preferences.dart';

// Material identifiers are already part of the shared setting definitions.
Widget _iosIcon(IconData icon) {
  final (symbol, color) = switch (icon) {
    Icons.language => (
      ios.CupertinoIcons.globe,
      ios.CupertinoColors.systemBlue,
    ),
    Icons.format_color_fill_outlined => (
      ios.CupertinoIcons.paintbrush_fill,
      ios.CupertinoColors.systemOrange,
    ),
    Icons.brightness_6_outlined => (
      ios.CupertinoIcons.circle_lefthalf_fill,
      ios.CupertinoColors.systemIndigo,
    ),
    Icons.schedule_rounded => (
      ios.CupertinoIcons.clock_fill,
      ios.CupertinoColors.systemGrey,
    ),
    Icons.api_outlined => (
      ios.CupertinoIcons.cube_box_fill,
      ios.CupertinoColors.systemPurple,
    ),
    Icons.build_circle_outlined => (
      ios.CupertinoIcons.hammer_fill,
      ios.CupertinoColors.systemGrey,
    ),
    Icons.code_outlined => (
      ios.CupertinoIcons.arrow_left_right,
      ios.CupertinoColors.systemBlue,
    ),
    Icons.person_outline_outlined => (
      ios.CupertinoIcons.person_crop_circle_fill,
      ios.CupertinoColors.systemBlue,
    ),
    Icons.high_quality => (
      ios.CupertinoIcons.slider_horizontal_3,
      ios.CupertinoColors.systemIndigo,
    ),
    Icons.image_outlined => (
      ios.CupertinoIcons.photo_fill,
      ios.CupertinoColors.systemGreen,
    ),
    Icons.group_outlined => (
      ios.CupertinoIcons.person_2_fill,
      ios.CupertinoColors.systemPurple,
    ),
    Icons.view_list_outlined => (
      ios.CupertinoIcons.doc_text_fill,
      ios.CupertinoColors.systemOrange,
    ),
    Icons.settings_backup_restore_outlined => (
      ios.CupertinoIcons.arrow_2_circlepath,
      ios.CupertinoColors.systemGreen,
    ),
    Icons.info_outline => (
      ios.CupertinoIcons.info_circle_fill,
      ios.CupertinoColors.systemBlue,
    ),
    _ => (icon, ios.CupertinoColors.systemGrey),
  };
  return Builder(
    builder: (context) {
      final tint = color.resolveFrom(context);
      return Container(
        width: AppMetrics.iconBox,
        height: AppMetrics.iconBox,
        decoration: ShapeDecoration(
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(AppMetrics.iconRadius),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(tint, ios.CupertinoColors.white, 0.09)!, tint],
          ),
        ),
        child: Icon(
          symbol,
          size: AppMetrics.preferenceGlyph,
          color: ios.CupertinoColors.white,
        ),
      );
    },
  );
}
