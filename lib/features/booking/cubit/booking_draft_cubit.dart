import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/result.dart';
import '../../packages/models/consult_package.dart';
import '../../packages/models/subscription.dart';
import '../models/booking.dart';
import '../models/consultant.dart';
import '../models/quote.dart';
import '../models/slot.dart';
import '../repo/booking_repository.dart';

enum BookingMode { package, direct, subscription }

class BookingDraftState extends Equatable {
  final BookingMode mode;
  final ConsultPackage? package;
  final Subscription? subscription;
  final Consultant? consultant;
  final String? date;
  final Slot? slot;
  final Quote? quote;
  final bool quoting;
  final bool submitting;

  const BookingDraftState({
    this.mode = BookingMode.package,
    this.package,
    this.subscription,
    this.consultant,
    this.date,
    this.slot,
    this.quote,
    this.quoting = false,
    this.submitting = false,
  });

  bool get isDirect => mode == BookingMode.direct;
  bool get isFromSubscription => mode == BookingMode.subscription;
  bool get requiresPaymentStep {
    if (isFromSubscription) return false;
    return quote?.requiresPayment ?? isDirect;
  }

  bool get readyForConfirm {
    if (consultant == null || date == null || slot == null) return false;
    return switch (mode) {
      BookingMode.package => package != null,
      BookingMode.direct => consultant!.canBookDirect,
      BookingMode.subscription => subscription != null,
    };
  }

  String get serviceLabel {
    if (isDirect) return ''; // caller uses tr('directConsultation')
    if (isFromSubscription) return subscription?.package.name ?? '';
    return package?.name ?? '';
  }

  BookingDraftState copyWith({
    BookingMode? mode,
    ConsultPackage? package,
    Subscription? subscription,
    Consultant? consultant,
    String? date,
    Slot? slot,
    Quote? quote,
    bool? quoting,
    bool? submitting,
    bool clearPackage = false,
    bool clearSubscription = false,
    bool clearConsultant = false,
    bool clearDate = false,
    bool clearSlot = false,
    bool clearQuote = false,
  }) {
    return BookingDraftState(
      mode: mode ?? this.mode,
      package: clearPackage ? null : package ?? this.package,
      subscription:
          clearSubscription ? null : subscription ?? this.subscription,
      consultant: clearConsultant ? null : consultant ?? this.consultant,
      date: clearDate ? null : date ?? this.date,
      slot: clearSlot ? null : slot ?? this.slot,
      quote: clearQuote ? null : quote ?? this.quote,
      quoting: quoting ?? this.quoting,
      submitting: submitting ?? this.submitting,
    );
  }

  @override
  List<Object?> get props => [
        mode,
        package,
        subscription,
        consultant,
        date,
        slot,
        quote,
        quoting,
        submitting,
      ];
}

class BookingDraftCubit extends Cubit<BookingDraftState> {
  BookingDraftCubit(this._repository) : super(const BookingDraftState());

  final BookingRepository _repository;
  int _quoteGen = 0;

  void reset() {
    _quoteGen++;
    emit(const BookingDraftState());
  }

  void startDirect() {
    _quoteGen++;
    emit(const BookingDraftState(mode: BookingMode.direct));
  }

  void startFromSubscription(Subscription subscription) {
    _quoteGen++;
    emit(BookingDraftState(
      mode: BookingMode.subscription,
      subscription: subscription,
      package: null,
    ));
  }

  void pickPackage(ConsultPackage package) {
    emit(state.copyWith(
      mode: BookingMode.package,
      package: package,
      clearSubscription: true,
      clearQuote: true,
    ));
    refreshQuote();
  }

  void pickConsultant(Consultant consultant) {
    emit(state.copyWith(
      consultant: consultant,
      clearDate: true,
      clearSlot: true,
      clearQuote: true,
    ));
    refreshQuote();
  }

  void pickDate(String date) {
    emit(state.copyWith(date: date, clearSlot: true, clearQuote: true));
    refreshQuote();
  }

  void pickSlot(Slot slot) {
    emit(state.copyWith(slot: slot));
    refreshQuote();
  }

  Future<void> refreshQuote() async {
    if (state.isFromSubscription) {
      emit(state.copyWith(
        quoting: false,
        quote: const Quote(
          amount: 0,
          amountFormatted: '',
          requiresPayment: false,
          coveredBySubscription: true,
        ),
      ));
      return;
    }

    final consultant = state.consultant;
    final package = state.package;
    if (state.isDirect) {
      if (consultant == null || !consultant.canBookDirect) {
        emit(state.copyWith(quoting: false, clearQuote: true));
        return;
      }
    } else if (package == null) {
      return;
    }

    final gen = ++_quoteGen;
    final date = state.date;
    final time = state.slot?.time;
    emit(state.copyWith(quoting: true));
    final result = await _repository.quote(
      packageId: state.isDirect ? null : package?.id,
      consultantId: consultant?.id,
      date: date,
      time: time,
    );
    if (isClosed || gen != _quoteGen) return;
    emit(state.copyWith(
      quoting: false,
      quote: result is Success<Quote> ? result.data : null,
      clearQuote: result is! Success<Quote>,
    ));
  }

  Future<Result<BookingCreateResult>?> submit({
    int? clientLocationId,
    int? paymentMethodId,
    String? cardToken,
    bool saveCard = false,
    String? notes,
  }) async {
    final consultant = state.consultant;
    final date = state.date;
    final slot = state.slot;
    if (consultant == null || date == null || slot == null) return null;

    if (state.isFromSubscription) {
      final subscription = state.subscription;
      if (subscription == null) return null;
      emit(state.copyWith(submitting: true));
      final result = await _repository.bookFromSubscription(
        subscriptionId: subscription.id,
        consultantId: consultant.id,
        date: date,
        time: slot.time,
        clientLocationId: clientLocationId,
        notes: notes,
      );
      if (!isClosed) emit(state.copyWith(submitting: false));
      return result.map(
        (data) => BookingCreateResult(
          booking: data.booking,
          updatedSubscription: data.subscription,
        ),
      );
    }

    if (state.isDirect && !consultant.canBookDirect) return null;
    final package = state.package;
    if (!state.isDirect && package == null) return null;

    emit(state.copyWith(submitting: true));
    final result = await _repository.createBooking(
      packageId: state.isDirect ? null : package!.id,
      consultantId: consultant.id,
      date: date,
      time: slot.time,
      clientLocationId: clientLocationId,
      paymentMethodId: paymentMethodId,
      cardToken: cardToken,
      saveCard: saveCard,
      notes: notes,
    );
    if (!isClosed) emit(state.copyWith(submitting: false));
    return result;
  }

  Future<Result<PaymentVerification>> verifyPayment(int paymentId) =>
      _repository.verifyPayment(paymentId);
}

extension<T> on Result<T> {
  Result<R> map<R>(R Function(T data) transform) {
    return switch (this) {
      Success(:final data) => Success(transform(data)),
      Err(:final failure) => Err(failure),
    };
  }
}
