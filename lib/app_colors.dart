import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'theme_controller.dart';

class AppColors {
  static bool get _d => ThemeController.isDark.value;


  static Color get green           => _d ? const Color(0xFF41785F) : const Color(0xFF5A9E48);
  static Color get lightGreen      => _d ? const Color(0xFFADC834) : const Color(0xFFDDF58A);
  static Color get blue            => _d ? const Color(0xFF19429B) : const Color(0xFF1C3F9A);
  static Color get teal            => _d ? const Color(0xFFE1F497) : const Color(0xFF32785F);
  static Color get blue_background => _d ? const Color(0xFF303B3F) : const Color(0xFFCDEBEE);
  static Color get cream           => _d ? const Color(0xFF356977) : const Color(0xFFF1F6F1);
  static Color get lime            => _d ? const Color(0xFFADC834) : const Color(0xFFE2F59A);
  static Color get dark            => _d ? const Color(0xFFFFFFFF) : const Color(0xFF1E2B33);
  static Color get grey            => _d ? const Color(0xFF979D9F) : const Color(0xFF6B7378);
  static Color get darkYellow      => _d ? const Color(0xFFD8AB39) : const Color(0xFF8D7B47);
  static Color get red             => _d ? const Color(0xFFBC504C) : const Color(0xFF851313);
  static Color get brightGreen     => _d ? const Color(0xFF73306C) : const Color(0xFF206D12);
  static Color get darkRed         => _d ? const Color(0xFF4E2C78) : const Color(0xFF440606);
  static Color get blurple         => _d ? const Color(0xFF7B3C3A) : const Color(0xFF493B54);

  static const onLime = Color(0xFF1E2B33);


  static Color get onCard => _d ? const Color(0xFFFFFFFF) : const Color(0xFFF1F6F1);
}

class RoomAttributeIcon extends StatelessWidget {
  final String? svg;
  final IconData? icon;
  final bool isTeal;
  const RoomAttributeIcon({super.key, this.svg, this.icon, this.isTeal = false});
  @override
  Widget build(BuildContext context) {
    if (svg != null) {
      return SvgPicture.asset(
        svg!,
        width: 24,
        height: 24,
        colorFilter: ColorFilter.mode(
          isTeal ? AppColors.teal : AppColors.lightGreen,
          BlendMode.srcIn,
        ),
      );
    } else if (icon != null) {
      return Icon(icon!, size: 24, color: isTeal ? AppColors.teal : AppColors.lightGreen);
    } else {
      return const SizedBox.shrink();
    }
  }
}

class RoomAttribute extends ListTile {
  final String name;
  final RoomAttributeIcon icon;
  const RoomAttribute({super.key, required this.name, required this.icon});
  @override
  Widget build(BuildContext context) {
    return Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            icon,
            const SizedBox(width: 5),
            Expanded(
                child: Text(name, style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: AppColors.onCard))),
          ],
        )
    );
  }
}

class AttributeTags {
  static const Map<String, Map<String, dynamic>> attributes = {
    "Power Outlets": {'name': "Power Outlets", 'icon': Icons.electrical_services},
    "Proper Seats": {'name': "Proper Seats", 'svg': "assets/icons/seats.svg"},
    "Greenboard": {'name': "Blackboard", 'svg': "assets/icons/blackboard.svg"},
    "Study chair": {'name': "Improper Seats", 'icon': Icons.airline_seat_recline_normal},
    "Circular Table": {'name': "Circular Table", 'icon': Icons.table_bar_outlined},
    'Locked': {'name': "Requires Keys", 'svg': 'assets/icons/locked.svg'},
    'Amphi shaped': {'name': "Amphitheatre", 'icon': Icons.stairs_outlined},
    'Internet DataPort (Student)': {'name': "Wired Network", 'icon': Icons.lan_outlined},
    'Online/Hbyrid Room': {'name': "Camera Installed", 'icon': Icons.videocam_outlined},
    'PC': {'name': "PC", 'icon': Icons.computer_outlined},
    'PC(Wacom)': {'name': "Drawable Display", 'icon': Icons.draw_outlined},
    'Projector Sys.': {'name': "Projector", 'icon': Icons.slideshow_outlined},
    'SimultaneousTranslation System': {'name': "Translation System", 'icon': Icons.translate},
    'Sound System': {'name': "Sound System", 'icon': Icons.speaker_outlined},
    'Whiteboard': {'name': "Whiteboard", 'svg': "assets/icons/blackboard.svg"},
    'Wireless Hand Mic.': {'name': "Handheld Mic", 'icon': Icons.mic_none_outlined},
    'Wireless Lavalier Mic.': {'name': "Clip-on Mic", 'icon': Icons.mic_external_on},
    'Without Window': {'name': "No Windows", 'icon': Icons.web_asset_off},
  };

  static Map<String, RoomAttributeIcon> attributeIcons = attributes.map((key, value) {
    if (value.containsKey('svg')) {
      return MapEntry(key, RoomAttributeIcon(svg: value['svg'], isTeal: true));
    } else if (value.containsKey('icon')) {
      return MapEntry(key, RoomAttributeIcon(icon: value['icon'], isTeal: true));
    } else {
      return MapEntry(key, const RoomAttributeIcon());
    }
  });

  static Map<String, RoomAttribute> attributeWidgets = attributes.map((key, value) {
    if (value.containsKey('svg')) {
      return MapEntry(key, RoomAttribute(name: value['name'], icon: RoomAttributeIcon(svg: value['svg'], isTeal: false)));
    } else if (value.containsKey('icon')) {
      return MapEntry(key, RoomAttribute(name: value['name'], icon: RoomAttributeIcon(icon: value['icon'], isTeal: false)));
    } else {
      return MapEntry(key, RoomAttribute(name: value['name'], icon: const RoomAttributeIcon()));
    }
  });
}

class CustomButton extends SizedBox {
  CustomButton({
    super.key,
    super.width,
    super.height,
    Color? background,
    Color foreground = AppColors.onLime,
    Color? border,
    VoidCallback? onPressed,
    required String text,
    double fontSize = 14,
  }) : super(
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: background ?? AppColors.lime,
        foregroundColor: foreground,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: BorderSide(color: border ?? AppColors.green),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );
}

class AllFloors{
  static String get(int floor) {
    if (floor == 0) {
      return "Ground Floor";
    } else if (floor == -1) {
      return "Lower Ground Floor";
    } else if (floor == 1) {
      return "${floor}st Floor";
    } else if (floor == 2) {
      return "${floor}nd Floor";
    } else if (floor == 3) {
      return "${floor}rd Floor";
    }
    return "${floor}th Floor";
  }
}