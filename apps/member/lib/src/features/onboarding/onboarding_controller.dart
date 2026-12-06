import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../providers.dart';

/// Where the person started: downloading the app (sign up or sign in),
/// or an invite link on the web.
enum EntryPath { signUp, signIn, webInvite }

@immutable
class OnboardingState {
  const OnboardingState({
    this.path = EntryPath.signUp,
    this.email = '',
    this.inviteSlug,
    this.company,
    this.fullName = '',
    this.size = SizeBand.twoToNine,
    this.interests = const {},
    this.notifications = true,
    this.faceId = true,
  });

  final EntryPath path;
  final String email;
  final String? inviteSlug;
  final CompanyMatch? company;
  final String fullName;
  final SizeBand size;

  /// Category ids picked on O5.
  final Set<String> interests;
  final bool notifications;
  final bool faceId;

  OnboardingState copyWith({
    EntryPath? path,
    String? email,
    String? inviteSlug,
    CompanyMatch? company,
    String? fullName,
    SizeBand? size,
    Set<String>? interests,
    bool? notifications,
    bool? faceId,
  }) => OnboardingState(
    path: path ?? this.path,
    email: email ?? this.email,
    inviteSlug: inviteSlug ?? this.inviteSlug,
    company: company ?? this.company,
    fullName: fullName ?? this.fullName,
    size: size ?? this.size,
    interests: interests ?? this.interests,
    notifications: notifications ?? this.notifications,
    faceId: faceId ?? this.faceId,
  );
}

/// Holds answers across the onboarding steps and calls the account
/// repository at the right moments.
class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => const OnboardingState();

  AccountRepository get _repo => ref.read(accountRepositoryProvider);

  void start(EntryPath path, {String? inviteSlug}) =>
      state = OnboardingState(path: path, inviteSlug: inviteSlug, email: state.email);

  void setCompany(CompanyMatch c) => state = state.copyWith(company: c);
  void setName(String n) => state = state.copyWith(fullName: n);
  void setSize(SizeBand s) => state = state.copyWith(size: s);
  void setEmail(String e) => state = state.copyWith(email: e.trim());
  void setNotifications(bool v) => state = state.copyWith(notifications: v);
  void setFaceId(bool v) => state = state.copyWith(faceId: v);

  void toggleInterest(String id) {
    final next = {...state.interests};
    if (!next.remove(id)) next.add(id);
    state = state.copyWith(interests: next);
  }

  Future<void> sendCode() => _repo.sendEmailCode(state.email, createUser: state.path != EntryPath.signIn);

  Future<AppUser> verify(String code) => _repo.verifyEmailCode(state.email, code);

  Future<AppUser> createBusiness() {
    final c = state.company;
    if (c == null) throw StateError('No company picked');
    return _repo.createBusiness(fullName: state.fullName.trim(), company: c, size: state.size, countryCode: 'GB');
  }

  Future<void> saveInterests() => _repo.setInterests(state.interests);
}

final onboardingProvider = NotifierProvider<OnboardingController, OnboardingState>(OnboardingController.new);

/// Simple email shape check; the real check is the code arriving.
bool looksLikeEmail(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
