import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

class Avatar extends StatelessWidget {
  const Avatar({super.key, this.url, this.name, this.radius = 24, this.isGroup = false});
  final String? url;
  final String? name;
  final double radius;
  final bool isGroup;

  @override
  Widget build(BuildContext context) {
    if (url != null && url!.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xFFDFE5E7),
        backgroundImage: CachedNetworkImageProvider(url!),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFDFE5E7),
      child: Icon(isGroup ? Icons.group : Icons.person, color: Colors.white, size: radius * 1.2),
    );
  }
}
