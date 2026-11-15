import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routes.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../l10n/strings.dart';
import '../cubit/booking_draft_cubit.dart';
import '../cubit/consultants_browse_cubit.dart';
import '../models/consultant.dart';

class ConsultantsPage extends StatelessWidget {
  const ConsultantsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ConsultantsBrowseCubit>().state;
    final draft = context.watch<BookingDraftCubit>().state;
    final c = context.col;
    return ScreenBody(
      bottomPad: 40,
      children: [
        BackHeader(tr('consultantsTitle')),
        if (draft.isFromSubscription && draft.subscription != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: cardDeco(context, radius: 12),
            child: Text(
              draft.subscription!.isUnlimited
                  ? tr('coveredByPackage')
                  : '${tr('coveredByPackage')} · ${tr('sessionsRemaining')} ${locNum(draft.subscription!.consultationsRemaining ?? 0)} ${tr('sessionsUnit')}',
              style: TextStyle(fontSize: 10, color: c.stone),
            ),
          ),
        TextField(
          onChanged: context.read<ConsultantsBrowseCubit>().setSearch,
          onSubmitted: (_) =>
              context.read<ConsultantsBrowseCubit>().applySearch(),
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 12, color: c.text),
          decoration: InputDecoration(
            hintText: tr('searchConsultants'),
            prefixIcon: const Icon(Icons.search, size: 18),
            suffixIcon: IconButton(
              icon: const Icon(Icons.arrow_forward, size: 18),
              onPressed: () =>
                  context.read<ConsultantsBrowseCubit>().applySearch(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _SpecChip(
              label: tr('allSpecializations'),
              selected: state.specialization == null,
              onTap: () => context
                  .read<ConsultantsBrowseCubit>()
                  .setSpecialization(null),
            ),
            for (final spec in state.specializations)
              _SpecChip(
                label: spec,
                selected: state.specialization == spec,
                onTap: () => context
                    .read<ConsultantsBrowseCubit>()
                    .setSpecialization(spec),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        if (state.loading)
          const SkeletonRows()
        else if (state.error != null)
          EmptyState(
            Icons.wifi_off_outlined,
            state.error!,
            cta: tr('retry'),
            onCta: () => context.read<ConsultantsBrowseCubit>().load(),
          )
        else if (state.items.isEmpty)
          EmptyState(Icons.person_outline, tr('noConsultants'))
        else ...[
          for (final staff in state.items)
            _ConsultantCard(
              staff: staff,
              showPrice: !draft.isFromSubscription,
              covered: draft.isFromSubscription,
              onTap: () {
                if (!draft.isFromSubscription &&
                    draft.isDirect &&
                    !staff.canBookDirect) {
                  showToast(context, tr('noConsultantPrice'), error: true);
                  return;
                }
                context.push(AppRoutes.consultantProfileOf(staff.id));
              },
              onBook: () {
                if (!draft.isFromSubscription && !staff.canBookDirect) {
                  showToast(context, tr('noConsultantPrice'), error: true);
                  return;
                }
                final draftCubit = context.read<BookingDraftCubit>();
                if (draftCubit.state.mode == BookingMode.package &&
                    draftCubit.state.package == null &&
                    !draftCubit.state.isFromSubscription) {
                  draftCubit.startDirect();
                }
                draftCubit.pickConsultant(staff);
                context.push(AppRoutes.consultantProfileOf(staff.id));
              },
            ),
          if (state.hasMore)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: AppButton(
                tr('loadMore'),
                variant: AppButtonVariant.outline,
                loading: state.loadingMore,
                onTap: state.loadingMore
                    ? null
                    : () => context.read<ConsultantsBrowseCubit>().loadMore(),
              ),
            ),
        ],
      ],
    );
  }
}

class _SpecChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SpecChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.col;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? c.primaryFill : c.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? c.primaryFill : c.line),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : c.stone,
            ),
          ),
        ),
      ),
    );
  }
}

class _ConsultantCard extends StatelessWidget {
  final Consultant staff;
  final bool showPrice;
  final bool covered;
  final VoidCallback onTap;
  final VoidCallback onBook;

  const _ConsultantCard({
    required this.staff,
    required this.showPrice,
    required this.covered,
    required this.onTap,
    required this.onBook,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.col;
    final canBook = covered || staff.canBookDirect;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: cardDeco(context, radius: 14),
        child: Row(children: [
          PersonAvatar(
            avatarInitial(staff.name),
            imageUrl: staff.avatarUrl,
            size: 48,
            fontSize: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  staff.name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  staff.title.isEmpty ? staff.specialization : staff.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: c.stone),
                ),
                if (staff.specialization.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    staff.specialization,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9, color: c.stone),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  covered
                      ? tr('coveredByPackage')
                      : (staff.canBookDirect
                          ? staff.priceLabel
                          : tr('noConsultantPrice')),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: canBook ? c.accent : c.stone,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: AppButton(
              tr('bookNow'),
              padV: 8,
              fontSize: 10,
              onTap: canBook ? onBook : null,
            ),
          ),
        ]),
      ),
    );
  }
}
