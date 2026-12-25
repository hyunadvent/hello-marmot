import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../services/friends.dart';
import '../services/save_service.dart';
import 'friend_popup.dart';
import 'friend_treat.dart';

/// 도감 맨 위: 만난 마멋 친구들. 못 만난 친구는 그림자로 보인다. 누르면 자세히 보고 로비에 세울 수 있다.
class FriendDex extends StatelessWidget {
  const FriendDex({super.key, required this.book});
  final FriendBook book;

  Future<void> _open(BuildContext context, MarmotFriend f) async {
    final met = book.met.contains(f), here = book.buddy == f;
    final r = await showMarmotPopup<bool>(
      context,
      title: met ? f.label : '누구일까요?',
      child: Column(
        children: [
          SizedBox(
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (met) const SunRays(size: 230),
                met ? FriendSprite(friend: f, height: 168, waving: true) : FriendShadow(friend: f, height: 160),
              ],
            ),
          ),
          if (met) ...[
            const SizedBox(height: 4),
            BondHearts(bond: book.bondOf(f), size: 19),
            Text(book.bondOf(f).label, style: const TextStyle(color: Wood.textSub, fontSize: 14.5, height: 1.3)),
          ],
          const SizedBox(height: 8),
          Text(
            met ? '"${f.hello}"' : '판을 깨서 발자국을 모으면 찾아와요.\n다음 친구까지 ${book.need - book.steps}개 남았어요.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: 'Jua', fontSize: 16, height: 1.35, color: Wood.text),
          ),
        ],
      ),
      actions:
          (ctx) => [
            if (met)
              PrimaryButton(
                label: here ? '로비에서 쉬게 하기' : '로비에 함께 서기',
                height: 52,
                fontSize: 19,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            SecondaryButton(label: '닫기', green: false, onPressed: () => Navigator.pop(ctx)),
          ],
    );
    if (r == true) await SaveService.instance.setBuddy(here ? null : f);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1CF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB5CC7E), width: 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('찾아온 친구들', style: AppText.heading),
              const Spacer(),
              Text('${book.met.length}/${MarmotFriend.values.length}', style: AppText.body),
            ],
          ),
          Text(
            book.complete ? '친구를 모두 만났어요!' : '다음 친구까지 발자국 ${book.need - book.steps}개',
            style: AppText.sub.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, box) {
              final w = (box.maxWidth - 18) / 4;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in MarmotFriend.values)
                    _Slot(
                      friend: f,
                      met: book.met.contains(f),
                      here: book.buddy == f,
                      width: w.floorToDouble(),
                      onTap: () => _open(context, f),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.friend, required this.met, required this.here, required this.width, required this.onTap});
  final MarmotFriend friend;
  final bool met, here;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = width * 0.92;
    return Semantics(
      button: true,
      label: met ? friend.label : '아직 못 만난 친구',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: width,
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
          decoration: BoxDecoration(
            color: met ? Wood.cream : const Color(0xFFDDE7B9),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: here ? const Color(0xFFE0A94A) : const Color(0xFFB5CC7E),
              width: here ? 2.4 : 1.4,
            ),
          ),
          child: Column(
            children: [
              SizedBox(
                height: h,
                child: FittedBox(
                  child:
                      met
                          ? FriendSprite(friend: friend, height: 80, still: true)
                          : FriendShadow(friend: friend, height: 80, color: const Color(0xFFA9BC78)),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  met ? friend.label : '???',
                  style: TextStyle(
                    fontFamily: 'Jua',
                    fontSize: 13.5,
                    height: 1.15,
                    color: met ? Wood.text : Wood.textSub,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
