import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/member_avatar.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';

/// 몇 개 남았는지와 함께 쓰는 사람들.
class ListProgress extends StatelessWidget {
  const new({
    required this.remaining,
    required this.total,
    required this.members,
    super.key,
  });

  static const _maxFaces = 3;

  final int remaining;
  final int total;
  final List<ListMember> members;

  @override
  Widget build(BuildContext context) {
    final faces = members.take(_maxFaces).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  '$remaining개만 더 담으면 끝!',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: NestColors.tomatoDeep, fontSize: 23),
                ),
                ExcludeSemantics(child: _Bar((total - remaining) / total)),
              ],
            ),
          ),
          if (faces.isNotEmpty)
            ExcludeSemantics(
              child: SizedBox(
                width: 38 + (faces.length - 1) * 28 + 4,
                height: 42,
                child: Stack(
                  children: [
                    for (final (index, member) in faces.indexed)
                      Positioned(
                        left: index * 28,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: NestColors.peach,
                              width: 3,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: MemberAvatar(
                              userId: member.userId,
                              name: member.displayName,
                              size: 36,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const new(this.value);

  final double value;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: 12,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFFF0BBAA),
      borderRadius: BorderRadius.circular(6),
    ),
    child: TweenAnimationBuilder(
      tween: Tween<double>(end: value),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 450),
      curve: Curves.easeOut,
      builder: (_, value, _) => FractionallySizedBox(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: value,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFE173), Color(0xFFF6AE1C)],
            ),
          ),
        ),
      ),
    ),
  );
}
