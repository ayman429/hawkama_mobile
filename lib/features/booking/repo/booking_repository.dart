import '../../../core/config.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/endpoints.dart';
import '../../../core/network/json_parse.dart';
import '../../../core/network/result.dart';
import '../../../l10n/strings.dart';
import '../../packages/models/subscription.dart';
import '../models/booking.dart';
import '../models/consultant.dart';
import '../models/quote.dart';
import '../models/slot.dart';

class ConsultantPage {
  final List<Consultant> items;
  final int page;
  final int lastPage;

  const ConsultantPage({
    required this.items,
    this.page = 1,
    this.lastPage = 1,
  });

  bool get hasMore => page < lastPage;
}

class SubscriptionBookingResult {
  final Booking booking;
  final Subscription? subscription;

  const SubscriptionBookingResult({
    required this.booking,
    this.subscription,
  });
}

class BookingRepository {
  BookingRepository(this._api);

  final ApiClient _api;

  Future<Result<List<Consultant>>> consultants({
    String? specialization,
    String? search,
  }) async {
    final page = await consultantsPage(
      specialization: specialization,
      search: search,
    );
    return switch (page) {
      Success(:final data) => Success(data.items),
      Err(:final failure) => Err(failure),
    };
  }

  Future<Result<ConsultantPage>> consultantsPage({
    String? specialization,
    String? search,
    int page = 1,
  }) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 150));
        var items = mockConsultants;
        if (specialization != null && specialization.isNotEmpty) {
          items = items
              .where((item) => item.specialization == specialization)
              .toList();
        }
        if (search != null && search.trim().isNotEmpty) {
          final q = search.trim().toLowerCase();
          items = items
              .where((item) =>
                  item.name.toLowerCase().contains(q) ||
                  item.title.toLowerCase().contains(q) ||
                  item.specialization.toLowerCase().contains(q))
              .toList();
        }
        return ConsultantPage(items: items, page: 1, lastPage: 1);
      }
      final envelope = await _api.getEnvelope(Endpoints.consultants, {
        if (specialization != null && specialization.isNotEmpty)
          'specialization': specialization,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
      });
      return ConsultantPage(
        items: asList(envelope.data, Consultant.fromJson),
        page: envelope.currentPage,
        lastPage: envelope.lastPage,
      );
    });
  }

  Future<Result<Consultant>> consultant(int id) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 150));
        final found = mockConsultants.where((item) => item.id == id);
        if (found.isEmpty) {
          throw ApiException(tr('loadFailed'),
              code: 'NOT_FOUND', statusCode: 404);
        }
        return found.first;
      }
      return Consultant.fromJson(
        asMap(await _api.get(Endpoints.consultant(id))),
      );
    });
  }

  Future<Result<List<String>>> availableDates(int consultantId, String month) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 150));
        return mockAvailableDates;
      }
      final data = asMap(await _api.get(
        Endpoints.availableDates(consultantId),
        {'month': month},
      ));
      return data['dates'] is List
          ? (data['dates'] as List).map((item) => '$item').toList()
          : const [];
    });
  }

  Future<Result<List<Slot>>> slots(int consultantId, String date) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 150));
        return mockSlots;
      }
      final data = asMap(await _api.get(
        Endpoints.slots(consultantId),
        {'date': date},
      ));
      return asList(data['slots'], Slot.fromJson);
    });
  }

  Future<Result<Quote>> quote({
    int? packageId,
    int? consultantId,
    String? date,
    String? time,
  }) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 250));
        if (packageId != null) {
          final pkg = mockPackages.firstWhere(
            (item) => item.id == packageId,
            orElse: () => mockPackages.first,
          );
          return Quote(
            amount: pkg.price,
            amountFormatted: pkg.priceFormatted,
            requiresPayment: true,
          );
        }
        final consultant = mockConsultants.firstWhere(
          (item) => item.id == consultantId,
          orElse: () => mockConsultants.first,
        );
        return Quote(
          amount: consultant.consultationPrice ?? 0,
          amountFormatted: consultant.priceLabel,
          requiresPayment: true,
        );
      }
      return Quote.fromJson(asMap(await _api.post(Endpoints.quote, {
        if (packageId != null) 'package_id': packageId,
        if (consultantId != null) 'consultant_id': consultantId,
        if (date != null) 'date': date,
        if (time != null) 'time': time,
      })));
    });
  }

  Future<Result<BookingCreateResult>> createBooking({
    int? packageId,
    required int consultantId,
    required String date,
    required String time,
    int? clientLocationId,
    int? paymentMethodId,
    String? cardToken,
    bool saveCard = false,
    String? notes,
  }) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 500));
        return BookingCreateResult(
          booking: Booking(
            id: 6,
            reference: 'BK-2026-000006',
            status: 'pending',
            statusLabel: tr('statusPending'),
            paymentStatus: 'paid',
            date: date,
            time: time,
            amountFormatted: packageId == null
                ? (mockConsultants
                        .where((item) => item.id == consultantId)
                        .firstOrNull
                        ?.priceLabel ??
                    '300.00 SAR')
                : mockPackages.first.priceFormatted,
            package: packageId == null
                ? null
                : BookingMini(packageId, mockPackages.first.name),
            consultant: BookingMini(
              consultantId,
              mockConsultants
                      .where((item) => item.id == consultantId)
                      .firstOrNull
                      ?.name ??
                  tr('sumConsultant'),
            ),
            consultantId: consultantId,
            meetingUrl: 'https://meet.google.com/abc-defg-hij',
          ),
          paymentStatus: 'paid',
        );
      }
      final response = await _api.postPreservingStatus(Endpoints.bookings, {
        if (packageId != null) 'package_id': packageId,
        'consultant_id': consultantId,
        'date': date,
        'time': time,
        if (clientLocationId != null) 'client_location_id': clientLocationId,
        if (paymentMethodId != null) 'payment_method_id': paymentMethodId,
        if (cardToken != null) 'card_token': cardToken,
        if (cardToken != null && saveCard) 'save_card': true,
        if (notes != null && notes.isNotEmpty) 'client_notes': notes,
      });
      final data = asMap(response.data);
      if (response.statusCode == 503) {
        final raw = asMap(response.rawBody);
        final pendingData =
            asMap(raw['data']).isNotEmpty ? asMap(raw['data']) : data;
        final payment = asMap(pendingData['payment']);
        return BookingCreateResult(
          booking: pendingData['booking'] is Map
              ? Booking.fromJson(asMap(pendingData['booking']))
              : null,
          paymentStatus: payment['status'] as String?,
          transactionUrl: payment['transaction_url'] as String?,
          paymentId: payment['id'] as int?,
          pendingConfirmation: true,
        );
      }
      final payment = asMap(data['payment']);
      return BookingCreateResult(
        booking: Booking.fromJson(asMap(data['booking'])),
        paymentStatus: payment['status'] as String?,
        transactionUrl: payment['transaction_url'] as String?,
        paymentId: payment['id'] as int?,
      );
    });
  }

  Future<Result<SubscriptionBookingResult>> bookFromSubscription({
    required int subscriptionId,
    required int consultantId,
    required String date,
    required String time,
    int? clientLocationId,
    String? notes,
  }) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 400));
        return SubscriptionBookingResult(
          booking: Booking(
            id: 7,
            reference: 'BK-2026-000007',
            status: 'pending',
            statusLabel: tr('statusPending'),
            paymentStatus: 'not_required',
            date: date,
            time: time,
            amountFormatted: '0.00 SAR',
            package: BookingMini(
              mockPackages[1].id,
              mockPackages[1].name,
            ),
            consultant: BookingMini(
              consultantId,
              mockConsultants
                      .where((item) => item.id == consultantId)
                      .firstOrNull
                      ?.name ??
                  tr('sumConsultant'),
            ),
            consultantId: consultantId,
            meetingUrl: 'https://meet.google.com/abc-defg-hij',
          ),
          subscription: Subscription(
            id: subscriptionId,
            package: BookingMini(mockPackages[1].id, mockPackages[1].name),
            status: 'active',
            consultationsLimit: 5,
            consultationsUsed: 1,
            consultationsRemaining: 4,
            endsAt: '2026-11-20T00:00:00+03:00',
            pricePaidFormatted: mockPackages[1].priceFormatted,
          ),
        );
      }
      final data = asMap(await _api.post(
        Endpoints.subscriptionBookings(subscriptionId),
        {
          'consultant_id': consultantId,
          'date': date,
          'time': time,
          if (clientLocationId != null) 'client_location_id': clientLocationId,
          if (notes != null && notes.isNotEmpty) 'client_notes': notes,
        },
      ));
      return SubscriptionBookingResult(
        booking: Booking.fromJson(asMap(data['booking'])),
        subscription: data['subscription'] is Map
            ? Subscription.fromJson(asMap(data['subscription']))
            : null,
      );
    });
  }

  Future<Result<PaymentVerification>> verifyPayment(int paymentId) {
    return guard(() async {
      final data =
          asMap(await _api.post(Endpoints.verifyPayment(paymentId), {}));
      final payment = asMap(data['payment']);
      return PaymentVerification(
        status: payment['status'] as String? ?? 'initiated',
        booking: data['booking'] is Map
            ? Booking.fromJson(asMap(data['booking']))
            : null,
        failureReason: payment['failure_reason'] as String?,
      );
    });
  }

  Future<Result<Booking>> booking(int id) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 150));
        final found = mockBookings.where((item) => item.id == id);
        if (found.isEmpty) {
          throw ApiException(tr('loadFailed'),
              code: 'NOT_FOUND', statusCode: 404);
        }
        final item = found.first;
        return item.copyWith(
          durationMinutes:
              item.durationMinutes == 0 ? 30 : item.durationMinutes,
          clientNotes: item.clientNotes.isEmpty && item.id == 5
              ? tr('mockBookingNote')
              : item.clientNotes,
          locationLabel: item.locationLabel.isEmpty
              ? '${tr('mockLocName')} — ${tr('mockLocCity')} — ${tr('mockLocAddress')}'
              : item.locationLabel,
          paymentLabel: item.paymentLabel.isNotEmpty
              ? item.paymentLabel
              : (item.paymentStatus == 'paid'
                  ? 'Visa •••• 4242'
                  : item.paymentStatus),
        );
      }
      return Booking.fromJson(asMap(await _api.get(Endpoints.booking(id))));
    });
  }

  Future<Result<List<Booking>>> bookings() {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 150));
        return mockBookings;
      }
      return asList(await _api.get(Endpoints.bookings), Booking.fromJson);
    });
  }

  Future<Result<void>> cancelBooking(int id, {String? reason}) {
    return guard(() async {
      if (AppConfig.useMock) {
        await Future.delayed(const Duration(milliseconds: 250));
        return;
      }
      await _api.post(Endpoints.cancelBooking(id), {
        if (reason != null && reason.trim().isNotEmpty)
          'reason': reason.trim(),
      });
    });
  }
}
