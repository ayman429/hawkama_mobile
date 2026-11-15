import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routes.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../l10n/strings.dart';
import '../cubit/booking_draft_cubit.dart';

class BookingTypePage extends StatelessWidget {
  const BookingTypePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.col;
    return ScreenBody(children: [
      BackHeader(tr('chooseBookingType')),
      const SizedBox(height: 8),
      _ChoiceCard(
        title: tr('chooseBookingDirect'),
        subtitle: tr('chooseBookingDirectSub'),
        icon: Icons.person_search_outlined,
        onTap: () {
          context.read<BookingDraftCubit>().startDirect();
          context.push(AppRoutes.consultants);
        },
        c: c,
      ),
      _ChoiceCard(
        title: tr('chooseBookingPackage'),
        subtitle: tr('chooseBookingPackageSub'),
        icon: Icons.workspace_premium_outlined,
        onTap: () {
          context.read<BookingDraftCubit>().reset();
          context.push(AppRoutes.bookingService);
        },
        c: c,
      ),
      _ChoiceCard(
        title: tr('myPackages'),
        subtitle: tr('bookFromBalance'),
        icon: Icons.card_membership_outlined,
        onTap: () => context.push(AppRoutes.packages),
        c: c,
      ),
    ]);
  }
}

class _ChoiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final AppColors c;

  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    required this.c,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: cardDeco(context, radius: 14),
        child: Row(children: [
          IconBox(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 10, color: c.stone, height: 1.4),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_left, color: c.stone, size: 18),
        ]),
      ),
    );
  }
}
