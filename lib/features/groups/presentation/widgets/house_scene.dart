import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/member_avatar.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/core/widgets/scene_banner.dart';
import 'package:nest/features/groups/domain/group.dart';

/// 구성원이 불 켜진 창문에 있는 집. 소유자는 빈 창문을 눌러 초대한다.
class HouseScene extends StatelessWidget {
  const new({required this.members, required this.onInvite, super.key});

  /// 그림 안에서의 창문 자리.
  static const _windows = [
    Offset(68, 162),
    Offset(138, 162),
    Offset(208, 162),
    Offset(74, 242),
    Offset(204, 242),
  ];

  final List<GroupMember> members;

  /// null 이면 초대할 수 없다.
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final isCrowded = members.length > _windows.length;
    final faces = members
        .take(isCrowded ? _windows.length - 1 : _windows.length)
        .toList();
    return SceneBanner(
      size: const Size(320, 346),
      // 넓거나 낮은 화면에서 잘려도 창문은 보인다.
      alignment: const Alignment(0, .52),
      maxHeightFactor:
          MediaQuery.orientationOf(context) == Orientation.landscape ? .7 : .5,
      child: Stack(
        children: [
          Positioned.fill(child: NestArt.scene(NestScene.house)),
          for (final (index, spot) in _windows.indexed)
            Positioned(
              left: spot.dx - 8,
              top: spot.dy - 5,
              width: 58,
              height: 58,
              child: switch (index) {
                _ when index < faces.length => _Window(
                  key: ValueKey(faces[index].userId),
                  isLit: true,
                  child: MemberAvatar(
                    userId: faces[index].userId,
                    name: faces[index].displayName,
                    size: 40,
                  ),
                ),
                _ when isCrowded => _Window(
                  isLit: true,
                  child: Text(
                    '+${members.length - faces.length}',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _ when onInvite != null => _InviteWindow(
                  // 같은 일을 하는 버튼을 두 번 읽지 않는다.
                  isAnnounced: index == faces.length,
                  onTap: onInvite!,
                ),
                _ => const _Window(isLit: false),
              },
            ),
        ],
      ),
    );
  }
}

class _InviteWindow extends StatelessWidget {
  const new({required this.isAnnounced, required this.onTap});

  final bool isAnnounced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: !isAnnounced,
    child: Semantics(
      button: true,
      label: '빈 창문, 구성원 초대',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: isAnnounced ? const Key('group.house.invite') : null,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: const _Window(
          isLit: false,
          child: Icon(Icons.add_rounded, size: 34, color: Colors.white),
        ),
      ),
    ),
  );
}

/// 구성원이 들어오면 불이 서서히 켜진다.
class _Window extends StatelessWidget {
  const new({required this.isLit, this.child, super.key});

  final bool isLit;
  final Widget? child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Column(
      children: [
        Expanded(
          child: TweenAnimationBuilder(
            tween: ColorTween(
              begin: const Color(0xFF3B4F86),
              end: isLit ? const Color(0xFFFFE28A) : const Color(0xFF3B4F86),
            ),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 700),
            builder: (_, color, child) => Container(
              width: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: const Color(0xFF8B4A1F), width: 4),
              ),
              child: child,
            ),
            child: child,
          ),
        ),
        const ColoredBox(
          color: Color(0xFFC98A4B),
          child: SizedBox(width: 58, height: 6),
        ),
      ],
    ),
  );
}
