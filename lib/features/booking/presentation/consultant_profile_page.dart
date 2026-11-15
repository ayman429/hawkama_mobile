import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth_gate.dart';
import '../../../core/di.dart';
import '../../../core/routes.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../l10n/strings.dart';
import '../cubit/booking_draft_cubit.dart';
import '../cubit/wizard_cubits.dart';
import '../models/consultant.dart';
import '../models/slot.dart';
import '../repo/booking_repository.dart';

class ConsultantProfilePage extends StatefulWidget {
  final int consultantId;
  const ConsultantProfilePage({super.key, required this.consultantId});

  @override
  State<ConsultantProfilePage> createState() => _ConsultantProfilePageState();
}

class _ConsultantProfilePageState extends State<ConsultantProfilePage> {
  Consultant? _consultant;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result =
        await getIt<BookingRepository>().consultant(widget.consultantId);
    if (!mounted) return;
    result.fold(
      (consultant) {
        context.read<BookingDraftCubit>().pickConsultant(consultant);
        context.read<ScheduleCubit>().loadMonth(consultant.id);
        setState(() {
          _consultant = consultant;
          _loading = false;
        });
      },
      (failure) => setState(() {
        _error = failure.message;
        _loading = false;
      }),
    );
  }

  Future<void> _pickDay(String ymd) async {
    final consultant = _consultant;
    if (consultant == null) return;
    context.read<BookingDraftCubit>().pickDate(ymd);
    await context.read<ScheduleCubit>().loadSlots(consultant.id, ymd);
  }

  Future<void> _continue() async {
    final draft = context.read<BookingDraftCubit>().state;
    if (draft.date == null || draft.slot == null) return;
    if (draft.isDirect && !(draft.consultant?.canBookDirect ?? false)) {
      showToast(context, tr('noConsultantPrice'), error: true);
      return;
    }
    final ok = await ensureLoggedIn(context);
    if (!ok || !context.mounted) return;
    context.push(AppRoutes.bookingConfirm);
  }

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<BookingDraftCubit>().state;
    final schedule = context.watch<ScheduleCubit>().state;
    final c = context.col;
    final consultant = _consultant;
    final canContinue = draft.date != null && draft.slot != null;
    final bottomLabel = draft.isFromSubscription
        ? tr('bookFromBalance')
        : (consultant?.canBookDirect == true
            ? '${tr('bookNow')} · ${consultant!.priceLabel}'
            : tr('bookNow'));

    return AppScaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                BackHeader(tr('consultantProfile')),
                if (_loading)
                  const SkeletonRows(count: 4)
                else if (_error != null || consultant == null)
                  EmptyState(
                    Icons.person_off_outlined,
                    _error ?? tr('loadFailed'),
                    cta: tr('retry'),
                    onCta: _load,
                  )
                else ...[
                  Center(
                    child: PersonAvatar(
                      avatarInitial(consultant.name),
                      imageUrl: consultant.avatarUrl,
                      size: 84,
                      fontSize: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    consultant.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    consultant.title.isEmpty
                        ? consultant.specialization
                        : consultant.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: c.stone),
                  ),
                  if (consultant.specialization.isNotEmpty &&
                      consultant.title.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      consultant.specialization,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10, color: c.stone),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        draft.isFromSubscription
                            ? tr('coveredByPackage')
                            : (consultant.canBookDirect
                                ? consultant.priceLabel
                                : tr('noConsultantPrice')),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: c.accent,
                        ),
                      ),
                    ),
                  ),
                  if (consultant.bio.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      tr('aboutConsultant'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      consultant.bio,
                      style: TextStyle(
                        fontSize: 11,
                        color: c.stone,
                        height: 1.6,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    tr('chooseSlot'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _MonthHeader(
                    month: schedule.month,
                    loading: schedule.loadingDates,
                    onPrev: () => context
                        .read<ScheduleCubit>()
                        .changeMonth(consultant.id, -1),
                    onNext: () => context
                        .read<ScheduleCubit>()
                        .changeMonth(consultant.id, 1),
                  ),
                  const SizedBox(height: 8),
                  _DaysStrip(
                    month: schedule.month,
                    enabled: schedule.dates.toSet(),
                    selected: draft.date,
                    onPick: _pickDay,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    draft.date == null
                        ? '${tr('availableTimes')} — ${tr('pickDayFirst')}'
                        : '${tr('availableTimes')} — ${locDate(draft.date!)}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (schedule.loadingSlots)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  else if (draft.date != null &&
                      (schedule.slots?.isEmpty ?? false))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(tr('noSlots'),
                            style: TextStyle(fontSize: 10, color: c.stone)),
                      ),
                    )
                  else if (schedule.slots != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final slot in schedule.slots!)
                          _SlotChip(
                            slot: slot,
                            selected: draft.slot?.time == slot.time,
                            onTap: () => context
                                .read<BookingDraftCubit>()
                                .pickSlot(slot),
                          ),
                      ],
                    ),
                ],
              ],
            ),
          ),
          if (!_loading && consultant != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: SafeArea(
                top: false,
                child: AppButton(
                  bottomLabel,
                  variant: AppButtonVariant.gold,
                  onTap: canContinue ? _continue : null,
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final DateTime month;
  final bool loading;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _MonthHeader({
    required this.month,
    required this.loading,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.col;
    return Row(children: [
      IconButton(
        onPressed: loading ? null : onPrev,
        icon: Icon(
          Directionality.of(context) == TextDirection.rtl
              ? Icons.chevron_right
              : Icons.chevron_left,
        ),
      ),
      Expanded(
        child: Text(
          '${locMonths[month.month - 1]} ${locNum(month.year)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
        ),
      ),
      IconButton(
        onPressed: loading ? null : onNext,
        icon: Icon(
          Directionality.of(context) == TextDirection.rtl
              ? Icons.chevron_left
              : Icons.chevron_right,
        ),
      ),
    ]);
  }
}

class _DaysStrip extends StatelessWidget {
  final DateTime month;
  final Set<String> enabled;
  final String? selected;
  final ValueChanged<String> onPick;

  const _DaysStrip({
    required this.month,
    required this.enabled,
    required this.selected,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.col;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final week = locWeekHeader;
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: daysInMonth,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, index) {
          final day = index + 1;
          final date = DateTime(month.year, month.month, day);
          final ymd =
              '${month.year}-${month.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
          final isEnabled = enabled.contains(ymd);
          final isSelected = selected == ymd;
          return GestureDetector(
            onTap: isEnabled ? () => onPick(ymd) : null,
            child: Opacity(
              opacity: isEnabled ? 1 : 0.35,
              child: Container(
                width: 52,
                decoration: BoxDecoration(
                  color: isSelected ? c.primaryFill : c.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected ? c.primaryFill : c.line,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      week[date.weekday % 7],
                      style: TextStyle(
                        fontSize: 9,
                        color: isSelected ? Colors.white70 : c.stone,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      locNum(day),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isSelected ? Colors.white : c.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  final Slot slot;
  final bool selected;
  final VoidCallback onTap;

  const _SlotChip({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.col;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.pickOn : c.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? AppColors.gold : c.line),
        ),
        child: Text(
          slot.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
        ),
      ),
    );
  }
}
