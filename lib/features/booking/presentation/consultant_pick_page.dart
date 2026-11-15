import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routes.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../l10n/strings.dart';
import '../cubit/booking_draft_cubit.dart';
import '../cubit/wizard_cubits.dart';
import '../models/consultant.dart';

class ConsultantPickPage extends StatelessWidget {
  const ConsultantPickPage({super.key});

  @override
  Widget build(BuildContext context) {
    final consultants = context.watch<ConsultantsCubit>().state;
    final draft = context.watch<BookingDraftCubit>().state;
    final c = context.col;
    final step = draft.isDirect || draft.isFromSubscription ? 0 : 1;
    return ScreenBody(children: [
      BackHeader(tr('chooseConsultant')),
      WizardSteps(step, compact: draft.isDirect || draft.isFromSubscription),
      if (draft.isFromSubscription && draft.subscription != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: cardDeco(context, radius: 12),
            child: Text(
              draft.subscription!.isUnlimited
                  ? tr('coveredByPackage')
                  : '${tr('coveredByPackage')} · ${tr('sessionsRemaining')} ${locNum(draft.subscription!.consultationsRemaining ?? 0)} ${tr('sessionsUnit')}',
              style: TextStyle(fontSize: 10, color: c.stone),
            ),
          ),
        ),
      if (consultants == null)
        const SkeletonRows()
      else if (consultants.isEmpty)
        EmptyState(Icons.person_outline, tr('noConsultants'))
      else
        for (final staff in consultants)
          _ConsultantPick(
            staff: staff,
            selected: draft.consultant?.id == staff.id,
            directMode: draft.isDirect,
            onTap: () {
              if (draft.isDirect && !staff.canBookDirect) {
                showToast(context, tr('noConsultantPrice'), error: true);
                return;
              }
              context.read<BookingDraftCubit>().pickConsultant(staff);
            },
            c: c,
          ),
      AppButton(
        tr('next'),
        onTap: draft.consultant == null
            ? null
            : () => context.push(AppRoutes.bookingSchedule),
      ),
    ]);
  }
}

class _ConsultantPick extends StatelessWidget {
  final Consultant staff;
  final bool selected;
  final bool directMode;
  final VoidCallback onTap;
  final AppColors c;

  const _ConsultantPick({
    required this.staff,
    required this.selected,
    required this.directMode,
    required this.onTap,
    required this.c,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = directMode && !staff.canBookDirect;
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: cardDeco(
            context,
            radius: 14,
            fill: selected ? c.pickOn : null,
            border: selected ? AppColors.gold : null,
          ),
          child: Row(children: [
            PersonAvatar(
              avatarInitial(staff.name),
              imageUrl: staff.avatarUrl,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    staff.name,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    staff.title.isEmpty ? staff.specialization : staff.title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9, color: c.stone),
                  ),
                  if (staff.specialization.isNotEmpty &&
                      staff.title.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      staff.specialization,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 9, color: c.stone),
                    ),
                  ],
                  if (directMode) ...[
                    const SizedBox(height: 4),
                    Text(
                      staff.canBookDirect
                          ? staff.priceLabel
                          : tr('noConsultantPrice'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: staff.canBookDirect ? c.accent : c.stone,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            RadioDot(selected),
          ]),
        ),
      ),
    );
  }
}
