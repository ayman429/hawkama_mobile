import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/consultant.dart';
import '../repo/booking_repository.dart';

class ConsultantsBrowseState extends Equatable {
  final List<Consultant> items;
  final List<String> specializations;
  final String search;
  final String? specialization;
  final bool loading;
  final bool loadingMore;
  final int page;
  final int lastPage;
  final String? error;

  const ConsultantsBrowseState({
    this.items = const [],
    this.specializations = const [],
    this.search = '',
    this.specialization,
    this.loading = true,
    this.loadingMore = false,
    this.page = 1,
    this.lastPage = 1,
    this.error,
  });

  bool get hasMore => page < lastPage;

  ConsultantsBrowseState copyWith({
    List<Consultant>? items,
    List<String>? specializations,
    String? search,
    String? specialization,
    bool clearSpecialization = false,
    bool? loading,
    bool? loadingMore,
    int? page,
    int? lastPage,
    String? error,
    bool clearError = false,
  }) {
    return ConsultantsBrowseState(
      items: items ?? this.items,
      specializations: specializations ?? this.specializations,
      search: search ?? this.search,
      specialization: clearSpecialization
          ? null
          : specialization ?? this.specialization,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      page: page ?? this.page,
      lastPage: lastPage ?? this.lastPage,
      error: clearError ? null : error ?? this.error,
    );
  }

  @override
  List<Object?> get props => [
        items,
        specializations,
        search,
        specialization,
        loading,
        loadingMore,
        page,
        lastPage,
        error,
      ];
}

class ConsultantsBrowseCubit extends Cubit<ConsultantsBrowseState> {
  ConsultantsBrowseCubit(this._repository)
      : super(const ConsultantsBrowseState()) {
    load();
  }

  final BookingRepository _repository;
  int _gen = 0;

  Future<void> load() async {
    final gen = ++_gen;
    emit(state.copyWith(loading: true, clearError: true, page: 1));
    final result = await _repository.consultantsPage(
      search: state.search,
      specialization: state.specialization,
      page: 1,
    );
    if (isClosed || gen != _gen) return;
    result.fold(
      (page) {
        final specs = {
          ...state.specializations,
          for (final item in page.items)
            if (item.specialization.isNotEmpty) item.specialization,
        }.toList()
          ..sort();
        emit(state.copyWith(
          loading: false,
          items: page.items,
          page: page.page,
          lastPage: page.lastPage,
          specializations: specs,
          clearError: true,
        ));
      },
      (failure) => emit(state.copyWith(
        loading: false,
        items: const [],
        error: failure.message,
      )),
    );
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    final gen = _gen;
    final next = state.page + 1;
    emit(state.copyWith(loadingMore: true));
    final result = await _repository.consultantsPage(
      search: state.search,
      specialization: state.specialization,
      page: next,
    );
    if (isClosed || gen != _gen) return;
    result.fold(
      (page) {
        final specs = {
          ...state.specializations,
          for (final item in page.items)
            if (item.specialization.isNotEmpty) item.specialization,
        }.toList()
          ..sort();
        emit(state.copyWith(
          loadingMore: false,
          items: [...state.items, ...page.items],
          page: page.page,
          lastPage: page.lastPage,
          specializations: specs,
        ));
      },
      (_) => emit(state.copyWith(loadingMore: false)),
    );
  }

  void setSearch(String value) {
    emit(state.copyWith(search: value));
  }

  Future<void> applySearch() => load();

  Future<void> setSpecialization(String? value) async {
    emit(state.copyWith(
      specialization: value,
      clearSpecialization: value == null || value.isEmpty,
    ));
    await load();
  }
}
